import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/storage_index_service.dart';
import '../browser/entry_actions.dart';
import '../shell.dart';
import '../widgets/common.dart';
import 'index_status.dart';

const _maxBlocks = 60;

/// "O que ocupa espaço": cada item é um bloco proporcional ao tamanho, colorido pelo tipo.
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
  bool _asList = false;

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
    _path = path;
  });

  bool _back() {
    if (_history.isEmpty) return false;
    setState(() => _path = _history.removeLast());
    return true;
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
              title: const Text('Abrir'),
              onTap: () {
                Navigator.pop(ctx);
                openEntry(context, entry);
              },
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_rounded),
              title: const Text('Mostrar na pasta'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
                Nav.instance.openFolder(parentOf(item.path));
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: Theme.of(ctx).colorScheme.error),
              title: const Text('Excluir'),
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

  Widget _page(BuildContext context) {
    final idx = _index.indexFor(_path);
    final items = idx?.children(_path).where((i) => !_removed.contains(i.path)).toList();
    final total = items?.fold<int>(0, (s, i) => s + i.size) ?? 0;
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
                  '${formatBytes(total)} em ${plural(items.length, 'item', 'itens')} • ${analyzedAgo(idx!.scannedAt)}',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
            ],
          ),
          bottom: busy
              ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2))
              : null,
          actions: [
            IndexRefreshButton(path: widget.root),
            IconButton(
              tooltip: _asList ? 'Ver mapa' : 'Ver lista',
              icon: Icon(_asList ? Icons.dashboard_rounded : Icons.view_list_rounded),
              onPressed: () => setState(() => _asList = !_asList),
            ),
            IconButton(
              tooltip: 'Abrir no navegador',
              icon: const Icon(Icons.folder_open_rounded),
              onPressed: () {
                Navigator.pop(context);
                Nav.instance.openFolder(_path);
              },
            ),
          ],
        ),
        body: _error != null
            ? EmptyState(icon: Icons.error_outline_rounded, title: 'Não foi possível analisar', message: _error)
            : items == null
            ? EmptyState(
                icon: Icons.donut_large_rounded,
                title: 'Medindo pastas…',
                message: plural(_index.scanned, 'arquivo', 'arquivos'),
                action: const SizedBox(width: 200, child: LinearProgressIndicator()),
              )
            : items.isEmpty
            ? const EmptyState(icon: Icons.folder_open_rounded, title: 'Pasta vazia')
            : _asList
            ? _list(items, total)
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Column(
                    children: [
                      Expanded(
                        child: Treemap(items: items, onTap: _tapItem),
                      ),
                      const SizedBox(height: 10),
                      _Legend(items: items),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _list(List<AnalysisItem> items, int total) => ListView.builder(
    itemCount: items.length,
    itemBuilder: (context, i) {
      final it = items[i];
      final frac = total > 0 ? it.size / total : 0.0;
      return ListTile(
        leading: FileIcon(path: it.path, isDir: it.isDir),
        title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(value: frac, minHeight: 6, color: _colorFor(context, it)),
              ),
              const SizedBox(width: 10),
              Text(formatPercent(frac)),
            ],
          ),
        ),
        trailing: Text(formatBytes(it.size), style: const TextStyle(fontWeight: FontWeight.w600)),
        onTap: () => _tapItem(it),
      );
    },
  );
}

Color _colorFor(BuildContext context, AnalysisItem? item) {
  final b = Theme.of(context).brightness;
  if (item == null) return b == Brightness.dark ? const Color(0xFF3A4660) : const Color(0xFFB8C0CE);
  if (item.isDir) return b == Brightness.dark ? folderColorDark : folderColorLight;
  return FileKind.of(item.path).color(b);
}

class Treemap extends StatelessWidget {
  const Treemap({super.key, required this.items, required this.onTap});
  final List<AnalysisItem> items;
  final void Function(AnalysisItem?) onTap;

  @override
  Widget build(BuildContext context) {
    final sorted = items.where((i) => i.size > 0).toList()..sort((a, b) => b.size.compareTo(a.size));
    final shown = sorted.take(_maxBlocks).toList();
    final restSize = sorted.skip(_maxBlocks).fold<int>(0, (s, i) => s + i.size);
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
                  rest: sorted.length - shown.length,
                  color: _colorFor(context, blocks[i].$2),
                  onTap: () => onTap(blocks[i].$2),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.item, required this.size, required this.rest, required this.color, required this.onTap});
  final AnalysisItem? item;
  final int size;
  final int rest;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = item?.name ?? '+${formatCount(rest)} menores';
    // Texto escuro em blocos claros (ex.: amarelo no tema claro), branco nos demais.
    final ink = color.computeLuminance() > .38 ? const Color(0xDD000000) : Colors.white;
    return Padding(
      padding: const EdgeInsets.all(1.5), // respiro entre blocos
      child: Tooltip(
        message: '$name\n${formatBytes(size)}',
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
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
                      if (c.maxHeight > 42) Text(formatBytes(size), style: TextStyle(color: ink, fontSize: 11.5)),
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
  const _Legend({required this.items});
  final List<AnalysisItem> items;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final entries = <String, Color>{};
    for (final i in items.take(_maxBlocks)) {
      if (i.isDir) {
        entries['Pastas'] = b == Brightness.dark ? folderColorDark : folderColorLight;
      } else {
        final k = FileKind.of(i.path);
        entries[k.label] = k.color(b);
      }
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
