import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/overview.dart';
import '../../core/platform_bridge.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart';
import '../browser/entry_more_actions.dart';
import '../widgets/common.dart';
import 'index_status.dart';

// Colunas da linha (tamanho, % do armazenamento, arquivos/pastas), iguais no cabeçalho fixo.
const _flex = (4, 4, 3);
const _iconGap = 52.0; // ícone 40 + 12
const _checkWidth = 48.0;

/// Itens por página pedidos ao índice.
const _pageSize = 500;

/// "Todos os arquivos" (ES All Files): pastas e arquivos da pasta aberta, maiores primeiro, com a fatia
/// do armazenamento e quantos arquivos/pastas há dentro. Entrar numa pasta é só consultar o índice.
/// Segurar seleciona; com seleção: tudo, intervalo, Mover para, Excluir.
class FolderSizesPage extends StatefulWidget {
  const FolderSizesPage({super.key, required this.root, this.path});
  final String root;
  final String? path; // pasta aberta ao entrar (padrão: a raiz)

  @override
  State<FolderSizesPage> createState() => _FolderSizesPageState();
}

class _FolderSizesPageState extends State<FolderSizesPage> {
  final _index = StorageIndexService.instance;
  late String _path = widget.path ?? widget.root;
  final List<String> _history = [];
  final Set<String> _selected = {};
  final Set<String> _removed = {}; // excluídos aqui, até o índice se atualizar
  String? _error;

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

  void _enter(String path) => setState(() {
    _history.add(_path);
    _path = path;
    _selected.clear();
  });

  void _back() => setState(() {
    _path = _history.removeLast();
    _selected.clear();
  });

  FsEntry _entry(AnalysisItem i) =>
      FsEntry(path: i.path, isDir: i.isDir, size: i.size, modified: i.modified ?? DateTime.now());

  void _toggle(String p) => setState(() => _selected.contains(p) ? _selected.remove(p) : _selected.add(p));

  void _tap(AnalysisItem it) {
    if (_selected.isNotEmpty) return _toggle(it.path);
    it.isDir ? _enter(it.path) : openEntry(context, _entry(it));
  }

  /// Marca tudo entre o primeiro e o último selecionados (como o "Selecionar intervalo" do ES).
  void _selectRange(List<SizedEntry> entries) {
    final picked = [
      for (final (i, e) in entries.indexed)
        if (_selected.contains(e.item.path)) i,
    ];
    if (picked.length < 2) return showSnack(context, context.l10n.analysisSelectRangeHint);
    setState(() => _selected.addAll([for (final e in entries.sublist(picked.first, picked.last + 1)) e.item.path]));
  }

  Future<void> _delete(List<String> paths) async {
    if (!await deleteFlow(context, paths) || !mounted) return;
    setState(() {
      _removed.addAll(paths);
      _selected.clear();
    });
  }

  Future<void> _move(List<String> paths) async {
    await copyToFlow(context, paths, move: true);
    if (mounted) setState(_selected.clear); // a lista acompanha o índice quando a transferência terminar
  }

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

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _index, builder: (context, _) => _page(context));

  // Itens de [_path] em páginas vindas do isolate do índice (uma pasta pode ter centenas de milhares).
  List<SizedEntry>? _entries;
  int _total = 0, _bytes = 0;
  (String, IndexInfo, int)? _shown, _asked; // pasta, geração e total de [_entries] / do último pedido
  bool _loadingMore = false;

  void _fetch(IndexInfo? idx, int whole) {
    if (idx == null) return;
    final key = (_path, idx, whole);
    if (key == _asked) return;
    _asked = key;
    _load(key, 0);
  }

  void _load((String, IndexInfo, int) key, int offset) {
    _folderPage(key.$1, key.$3, offset).then(
      (c) {
        if (!mounted || key != _asked) return;
        setState(() {
          _entries = offset == 0 ? c.entries : [...?_entries, ...c.entries];
          _total = c.total;
          _bytes = c.bytes;
          _shown = key;
          _loadingMore = false;
        });
      },
      onError: (Object e) {
        if (mounted) setState(() => _error = '$e');
      },
    );
  }

  void _loadMore() {
    final key = _shown, have = _entries?.length ?? 0;
    if (_loadingMore || key == null || key != _asked || have >= _total) return;
    _loadingMore = true;
    _load(key, have);
  }

  // Estático: a closure vai para o isolate do índice (nada do State junto).
  static Future<FolderChunk> _folderPage(String path, int whole, int offset) => StorageIndexService.instance.query(
    path,
    (i) => folderPage(i, path, whole: whole, offset: offset, limit: _pageSize),
  );

  Widget _page(BuildContext context) {
    final idx = _index.indexFor(widget.root);
    final vol = AppState.instance.volumeOf(widget.root);
    final whole = vol != null && vol.total > 0 ? vol.total : _index.summaryOf(widget.root)?.size ?? 0;
    _fetch(idx, whole);
    final here = _shown?.$1 == _path;
    final entries = here ? _entries?.where((e) => !_removed.contains(e.item.path)).toList() : null;
    final parent = here ? _bytes : 0;
    final selecting = _selected.isNotEmpty;
    return PopScope(
      canPop: _history.isEmpty && !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        selecting ? setState(_selected.clear) : _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(selecting ? context.l10n.nSelected(_selected.length) : context.l10n.analysisAllFiles),
          actions: [
            if (selecting && entries != null) ...[
              IconButton(
                tooltip: context.l10n.analysisSelectRange,
                icon: const Icon(Icons.compare_arrows_rounded),
                onPressed: () => _selectRange(entries),
              ),
              IconButton(
                tooltip: context.l10n.analysisSelectAll,
                icon: const Icon(Icons.select_all_rounded),
                onPressed: () => setState(() => _selected.addAll(entries.map((e) => e.item.path))),
              ),
            ] else
              IndexRefreshButton(path: widget.root),
          ],
          bottom: _header(context, idx != null && _index.isBusy(widget.root)),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selecting && entries != null) _selectionBar(entries),
            if (vol != null && vol.total > 0) _footer(context, vol),
          ],
        ),
        body: _error != null
            ? EmptyState(
                icon: Icons.error_outline_rounded,
                title: context.l10n.analysisCouldNotAnalyze,
                message: _error,
              )
            : entries == null
            ? EmptyState(
                icon: Icons.folder_copy_rounded,
                title: context.l10n.analysisMeasuringFolders,
                message: context.l10n.nFiles(_index.scanned),
                action: const SizedBox(width: 200, child: LinearProgressIndicator()),
              )
            : entries.isEmpty
            ? EmptyState(icon: Icons.folder_open_rounded, title: context.l10n.analysisEmptyFolder)
            : ListView.builder(
                key: PageStorageKey(_path),
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 16),
                itemCount: entries.length,
                itemBuilder: (context, i) {
                  if (i >= entries.length - 50) _loadMore();
                  return _Row(
                    entry: entries[i],
                    ofParent: parent > 0 ? entries[i].item.size / parent : 0,
                    selected: _selected.contains(entries[i].item.path),
                    onTap: () => _tap(entries[i].item),
                    onToggle: () => _toggle(entries[i].item.path),
                  );
                },
              ),
      ),
    );
  }

  /// Cabeçalho fixo: caminho clicável e os nomes das colunas.
  PreferredSizeWidget _header(BuildContext context, bool busy) {
    final scheme = Theme.of(context).colorScheme;
    final crumbs = _crumbs();
    final label = TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600);
    return PreferredSize(
      preferredSize: const Size.fromHeight(68),
      child: Column(
        children: [
          SizedBox(
            height: 40,
            // Caminho começa à esquerda; se não couber, rola e a pasta atual fica à vista (à direita).
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: box.maxWidth - 16),
                  child: Row(
                    children: [
                      for (final (i, (name, path)) in crumbs.indexed) ...[
                        if (i > 0) const Icon(Icons.chevron_right_rounded, size: 18),
                        TextButton(
                          onPressed: path == _path ? null : () => _enter(path),
                          child: Text(name, style: TextStyle(fontWeight: path == _path ? FontWeight.w700 : null)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8 + 12 + _iconGap, 4, 8 + _checkWidth, 6),
            child: Row(
              children: [
                Expanded(
                  flex: _flex.$1,
                  child: Text(context.l10n.size, style: label),
                ),
                Expanded(
                  flex: _flex.$2,
                  child: Text(context.l10n.analysisPercentOfTotal, style: label),
                ),
                Expanded(
                  flex: _flex.$3,
                  child: Text(context.l10n.analysisFilesFoldersColumn, textAlign: TextAlign.end, style: label),
                ),
              ],
            ),
          ),
          SizedBox(height: 2, child: busy ? const LinearProgressIndicator(minHeight: 2) : null),
        ],
      ),
    );
  }

  Widget _selectionBar(List<SizedEntry> entries) {
    final paths = _selected.toList();
    Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label),
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(56)),
      ),
    );
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            action(Icons.drive_file_move_rounded, context.l10n.analysisMoveTo, () => _move(paths)),
            action(Icons.delete_outline_rounded, context.l10n.delete, () => _delete(paths)),
            if (paths.length == 1)
              action(Icons.more_horiz_rounded, context.l10n.analysisMore, () {
                final item = entries.firstWhere((e) => e.item.path == paths.single).item;
                setState(_selected.clear);
                showEntryMenu(context, _entry(item));
              }),
          ],
        ),
      ),
    );
  }

  /// Rodapé fixo como o do ES: total, usado (na cor de status) e livre.
  Widget _footer(BuildContext context, StorageVolume v) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    const value = TextStyle(fontSize: 13, fontWeight: FontWeight.w700);
    Widget cell(String label, String text, [Color? color]) => Expanded(
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label ', style: muted),
            TextSpan(
              text: text,
              style: value.copyWith(color: color),
            ),
          ],
        ),
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    return Material(
      color: scheme.surfaceContainerLow,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              cell(context.l10n.analysisPartTotal, formatBytes(v.total)),
              cell(context.l10n.analysisUsed, formatBytes(v.used), UsageBar.statusColor(v.used / v.total)),
              cell(context.l10n.analysisFree, formatBytes(v.free)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.entry,
    required this.ofParent,
    required this.selected,
    required this.onTap,
    required this.onToggle,
  });
  final SizedEntry entry;
  final double ofParent; // fração do total da pasta aberta: quanto a linha se enche
  final bool selected;
  final VoidCallback onTap, onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final it = entry.item;
    final bar = it.isDir ? scheme.primary : FileKind.of(it.path).color(theme.brightness);
    final muted = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? scheme.secondaryContainer : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onToggle,
          // Como no ES: a própria linha se enche conforme o peso do item na pasta aberta.
          child: CustomPaint(
            painter: _FillPainter(ofParent.clamp(0, 1).toDouble(), bar.withValues(alpha: .32)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 0, 10),
              child: Row(
                children: [
                  FileIcon(path: it.path, isDir: it.isDir, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              flex: _flex.$1,
                              child: Text(
                                formatBytes(it.size),
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                            ),
                            Expanded(
                              flex: _flex.$2,
                              child: Text(formatPercent(entry.share), style: muted),
                            ),
                            Expanded(
                              flex: _flex.$3,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  it.isDir ? '${formatCount(entry.files)} / ${formatCount(entry.dirs)}' : '1 / 0',
                                  style: muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: _checkWidth,
                    child: Checkbox(shape: const CircleBorder(), value: selected, onChanged: (_) => onToggle()),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FillPainter extends CustomPainter {
  const _FillPainter(this.fraction, this.color);
  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & Size(size.width * fraction, size.height), Paint()..color = color);

  @override
  bool shouldRepaint(_FillPainter old) => old.fraction != fraction || old.color != color;
}
