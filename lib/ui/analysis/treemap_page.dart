import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/overview.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart';
import '../shell.dart';
import '../widgets/common.dart';
import 'folder_sizes_page.dart';
import 'index_status.dart';

const _maxBlocks = 60;

/// Itens pedidos ao índice por pasta: os maiores; o resto entra somado no bloco "outros".
const _fetchLimit = 200;

/// "O que ocupa espaço": cada item é um bloco proporcional ao tamanho, colorido pelo tipo. A versão em
/// lista é "Todos os arquivos" ([FolderSizesPage]).
class TreemapPage extends StatefulWidget {
  const TreemapPage({super.key, required this.root});
  final String root;

  @override
  State<TreemapPage> createState() => _TreemapPageState();
}

class _TreemapPageState extends State<TreemapPage> {
  final _index = StorageIndexService.instance;
  late String _path = widget.root;
  final List<String> _history = [];
  final Set<String> _removed = {}; // excluídos aqui, até o índice se atualizar
  String? _error;
  bool _zoomIn = true; // direção da animação: entrando numa pasta ou voltando

  @override
  void initState() {
    super.initState();
    _index
        .ensureLoaded(widget.root)
        .then(
          (_) {},
          onError: (Object e) {
            if (mounted) setState(() => _error = '$e');
          },
        );
  }

  // Navegar é só consultar o índice: nenhuma varredura por pasta.
  void _enter(String path) => setState(() {
    _history.add(_path);
    _zoomIn = path.length > _path.length;
    _path = path;
  });

  bool _back() {
    if (_history.isEmpty) return false;
    setState(() {
      _zoomIn = false;
      _path = _history.removeLast();
    });
    return true;
  }

  /// Toque longo: o mesmo menu do navegador (abrir, copiar, mover, excluir…).
  void _menu(AnalysisItem item) => showEntryMenu(
    context,
    FsEntry(path: item.path, isDir: item.isDir, size: item.size, modified: item.modified ?? DateTime.now()),
  );

  /// Caminho de [widget.root] até a pasta aberta, cada parte clicável.
  List<(String, String)> _crumbs() {
    final out = [(AppState.instance.displayName(widget.root), widget.root)];
    var at = widget.root;
    for (final part in _path.substring(min(widget.root.length, _path.length)).split(RegExp(r'[\\/]'))) {
      if (part.isEmpty) continue;
      at = joinPath(at, part);
      out.add((part, at));
    }
    return out;
  }

  PreferredSizeWidget _breadcrumb(bool busy) {
    final crumbs = _crumbs();
    return PreferredSize(
      preferredSize: const Size.fromHeight(42),
      child: Column(
        children: [
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              reverse: true, // a pasta atual fica sempre à vista
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final (i, (label, path)) in crumbs.indexed.toList().reversed)
                  Row(
                    children: [
                      if (i > 0) const Icon(Icons.chevron_right_rounded, size: 18),
                      TextButton(
                        onPressed: path == _path ? null : () => _enter(path),
                        child: Text(label, style: TextStyle(fontWeight: path == _path ? FontWeight.w700 : null)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          SizedBox(height: 2, child: busy ? const LinearProgressIndicator(minHeight: 2) : null),
        ],
      ),
    );
  }

  void _tapItem(AnalysisItem? item) {
    if (item == null) return;
    if (item.isDir) return _enter(item.path);
    _showFile(item);
  }

  Future<void> _showFile(AnalysisItem item) async {
    final entry = FsEntry(path: item.path, isDir: false, size: item.size, modified: item.modified ?? DateTime.now());
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: FileIcon(path: item.path, isDir: false),
              title: Text(item.name, maxLines: 2),
              subtitle: Text(formatBytes(item.size)),
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded),
              title: Text(ctx.l10n.open),
              onTap: () {
                Navigator.pop(ctx);
                openEntry(context, entry);
              },
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_rounded),
              title: Text(ctx.l10n.analysisShowInFolder),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
                Nav.instance.openFolder(parentOf(item.path));
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: Theme.of(ctx).colorScheme.error),
              title: Text(ctx.l10n.delete),
              onTap: () async {
                Navigator.pop(ctx);
                if (await deleteFlow(context, [item.path])) setState(() => _removed.add(item.path));
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _index, builder: (context, _) => _page(context));

  FolderChunk? _chunk;
  (String, IndexInfo)? _shown, _asked; // pasta e geração de [_chunk] / do último pedido

  /// Pede ao isolate do índice os maiores itens de [_path] quando a pasta ou a geração mudam.
  void _fetch(IndexInfo? idx) {
    if (idx == null) return;
    final key = (_path, idx);
    if (key == _asked) return;
    _asked = key;
    _children(_path).then(
      (c) {
        if (!mounted || key != _asked) return;
        setState(() {
          _chunk = c;
          _shown = key;
        });
      },
      onError: (Object e) {
        if (mounted) setState(() => _error = '$e');
      },
    );
  }

  // Estático: a closure vai para o isolate do índice (nada do State junto).
  static Future<FolderChunk> _children(String path) =>
      StorageIndexService.instance.query(path, (i) => folderPage(i, path, whole: 0, limit: _fetchLimit));

  Widget _page(BuildContext context) {
    final idx = _index.indexFor(_path);
    _fetch(idx);
    final chunk = _shown?.$1 == _path ? _chunk : null;
    final items = chunk?.entries.map((e) => e.item).where((i) => !_removed.contains(i.path)).toList();
    final kinds = {for (final e in chunk?.entries ?? const <SizedEntry>[]) e.item.path: ?e.mainKind};
    final more = chunk == null
        ? (0, 0)
        : (chunk.total - chunk.entries.length, chunk.bytes - chunk.entries.fold<int>(0, (s, e) => s + e.item.size));
    final total = (items?.fold<int>(0, (s, i) => s + i.size) ?? 0) + more.$2;
    final busy = items != null && _index.isBusy(_path);
    return PopScope(
      canPop: _history.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppState.instance.displayName(_path),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              if (items != null)
                Text(
                  '${context.l10n.analysisSizeInItems(items.length + more.$1, formatBytes(total))} • ${analyzedAgo(idx!.scannedAt)}',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
            ],
          ),
          bottom: _breadcrumb(busy),
          actions: [
            IndexRefreshButton(path: widget.root),
            IconButton(
              tooltip: context.l10n.analysisViewList,
              icon: const Icon(Icons.view_list_rounded),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FolderSizesPage(root: widget.root, path: _path),
                ),
              ),
            ),
            IconButton(
              tooltip: context.l10n.analysisOpenInBrowser,
              icon: const Icon(Icons.folder_open_rounded),
              onPressed: () {
                Navigator.pop(context);
                Nav.instance.openFolder(_path);
              },
            ),
          ],
        ),
        body: _error != null
            ? EmptyState(
                icon: Icons.error_outline_rounded,
                title: context.l10n.analysisCouldNotAnalyze,
                message: _error,
              )
            : items == null
            ? EmptyState(
                icon: Icons.donut_large_rounded,
                title: context.l10n.analysisMeasuringFolders,
                message: context.l10n.nFiles(_index.scanned),
                action: const SizedBox(width: 200, child: LinearProgressIndicator()),
              )
            : items.isEmpty
            ? EmptyState(icon: Icons.folder_open_rounded, title: context.l10n.analysisEmptyFolder)
            : AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: _zoomIn ? .9 : 1.08, end: 1).animate(anim),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(_path),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: Column(
                        children: [
                          Expanded(
                            child: Treemap(items: items, kinds: kinds, onTap: _tapItem, onLongPress: _menu, more: more),
                          ),
                          const SizedBox(height: 10),
                          _Legend(items: items, kinds: kinds),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Arquivos na cor do tipo (paleta validada), pastas na do tipo que mais ocupa dentro delas.
Color _colorFor(BuildContext context, AnalysisItem? item, Map<String, FileKind> kinds) {
  final theme = Theme.of(context);
  if (item == null) return theme.colorScheme.surfaceContainerHigh;
  return (kinds[item.path] ?? FileKind.of(item.path)).color(theme.brightness);
}

class Treemap extends StatelessWidget {
  const Treemap({
    super.key,
    required this.items,
    required this.kinds,
    required this.onTap,
    this.onLongPress,
    this.more = (0, 0),
  });
  final List<AnalysisItem> items;
  final Map<String, FileKind> kinds; // pasta -> tipo que mais ocupa dentro dela

  /// Itens que não vieram em [items] (a pasta tem mais): quantos e quanto somam. Entram no bloco "outros".
  final (int, int) more;
  final void Function(AnalysisItem?) onTap;
  final void Function(AnalysisItem)? onLongPress;

  @override
  Widget build(BuildContext context) {
    final sorted = items.where((i) => i.size > 0).toList()..sort((a, b) => b.size.compareTo(a.size));
    final shown = sorted.take(_maxBlocks).toList();
    final restSize = sorted.skip(_maxBlocks).fold<int>(0, (s, i) => s + i.size) + more.$2;
    final blocks = <(int, AnalysisItem?)>[for (final i in shown) (i.size, i), if (restSize > 0) (restSize, null)]
      ..sort((a, b) => b.$1.compareTo(a.$1));
    return LayoutBuilder(
      builder: (context, c) {
        final rects = squarify([for (final b in blocks) b.$1.toDouble()], Rectangle(0, 0, c.maxWidth, c.maxHeight));
        return Stack(
          children: [
            for (final (i, r) in rects.indexed)
              Positioned(
                left: r.left,
                top: r.top,
                width: r.width,
                height: r.height,
                child: _Block(
                  item: blocks[i].$2,
                  size: blocks[i].$1,
                  rest: sorted.length - shown.length + more.$1,
                  color: _colorFor(context, blocks[i].$2, kinds),
                  onTap: () => onTap(blocks[i].$2),
                  onLongPress: blocks[i].$2 == null || onLongPress == null ? null : () => onLongPress!(blocks[i].$2!),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.item,
    required this.size,
    required this.rest,
    required this.color,
    required this.onTap,
    this.onLongPress,
  });
  final AnalysisItem? item;
  final int size;
  final int rest;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final name = item?.name ?? context.l10n.analysisSmallerItems(rest);
    // Texto escuro em blocos claros (ex.: amarelo no tema claro), branco nos demais.
    final ink = color.computeLuminance() > .38 ? const Color(0xDD000000) : Colors.white;
    return Padding(
      padding: const EdgeInsets.all(1.5), // respiro entre blocos
      child: Tooltip(
        message: '$name\n${formatBytes(size)}',
        triggerMode: TooltipTriggerMode.manual, // no toque, segurar abre o menu; no mouse segue no hover
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: LayoutBuilder(
              builder: (context, c) {
                if (c.maxWidth < 44 || c.maxHeight < 22) return const SizedBox.expand();
                return Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (item?.isDir == true && c.maxWidth > 70)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(Icons.folder_rounded, size: 14, color: ink),
                            ),
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                      if (c.maxHeight > 42)
                        Text(formatBytes(size), style: TextStyle(color: ink.withValues(alpha: .72), fontSize: 11.5)),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.items, required this.kinds});
  final List<AnalysisItem> items;
  final Map<String, FileKind> kinds;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final entries = <String, Color>{};
    for (final i in items.take(_maxBlocks)) {
      final k = kinds[i.path] ?? FileKind.of(i.path);
      entries[k.label] = k.color(b);
    }
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        for (final e in entries.entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: e.value, borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: 6),
              Text(e.key, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
      ],
    );
  }
}
