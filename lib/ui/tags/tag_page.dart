import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/name_query.dart';
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../../core/tags.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_widgets.dart';
import '../browser/entry_actions.dart';
import '../shell.dart';
import '../widgets/common.dart';
import '../widgets/drag_select.dart';
import '../widgets/line_icon.dart';
import 'tag_widgets.dart';

/// O que uma etiqueta marca, de qualquer pasta.
class TagPage extends StatefulWidget {
  const TagPage(this.id, {super.key});
  final int id;

  @override
  State<TagPage> createState() => _TagPageState();
}

// Nível superior: a closure vai para o isolate do índice.
Map<String, int> Function(StorageIndex) _sizes(List<String> dirs) =>
    (i) => {for (final d in dirs) d: i.nodeAt(d)?.size ?? 0};

class _TagPageState extends State<TagPage> {
  List<AnalysisItem>? _items;
  Map<String, int> _folderSizes = const {};
  final _selected = <String>{};
  final _search = TextEditingController();
  bool _searching = false;
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    Tags.instance.addListener(_load);
    _load();
    AppState.instance.findLostTags().ignore(); // outro app pode ter mudado algo de lugar com o Nexa aberto
  }

  @override
  void dispose() {
    Tags.instance.removeListener(_load);
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ask = ++_asked;
    final items = await Tags.instance.list(widget.id);
    if (!mounted || ask != _asked) return; // mudou de novo: vale o pedido mais novo
    setState(() {
      _items = items;
      _selected.retainAll({for (final i in items) i.path});
    });
    final sizes = <String, int>{};
    for (final v in AppState.instance.volumes) {
      final dirs = [
        for (final i in items)
          if (i.isDir && isWithin(v.path, i.path)) i.path,
      ];
      if (dirs.isEmpty || StorageIndexService.instance.indexFor(v.path) == null) continue;
      try {
        sizes.addAll(await StorageIndexService.instance.query(v.path, _sizes(dirs)));
      } on Object catch (e) {
        debugPrint('Tamanho das pastas etiquetadas: $e'); // a lista funciona igual, só o total fica menor
      }
    }
    if (mounted && ask == _asked) setState(() => _folderSizes = sizes);
  }

  List<AnalysisItem> get _shown {
    final items = _items ?? const <AnalysisItem>[], q = _search.text.trim();
    if (!_searching || q.isEmpty) return items;
    final query = NameQuery(q);
    return [
      for (final i in items)
        if (query.matches(i.name)) i,
    ];
  }

  int _bytes(Iterable<AnalysisItem> items) =>
      items.fold(0, (s, i) => s + (i.isDir ? _folderSizes[i.path] ?? 0 : i.size));

  FsEntry _entry(AnalysisItem i) =>
      FsEntry(path: i.path, isDir: i.isDir, size: i.size, modified: i.modified ?? DateTime.now());

  void _open(AnalysisItem i) {
    if (_selected.isNotEmpty) return _toggle(i.path);
    if (i.isDir) {
      Navigator.pop(context);
      return Nav.instance.openFolder(i.path);
    }
    openEntry(
      context,
      _entry(i),
      siblings: [
        for (final s in _shown)
          if (!s.isDir) _entry(s),
      ],
    );
  }

  void _toggle(String path) => setState(() => _selected.remove(path) || _selected.add(path));

  void _closeSearch() => setState(() {
    _searching = false;
    _search.clear();
  });

  Future<void> _untag() async {
    final paths = _selected.toList();
    await Tags.instance.apply(paths, {widget.id: false});
    if (!mounted) return;
    showSnack(
      context,
      context.l10n.tagRemovedFrom(paths.length),
      action: (context.l10n.tagUndo, () => Tags.instance.apply(paths, {widget.id: true})),
    );
  }

  void _copy(List<AnalysisItem> items) {
    AppState.instance.setClipboard([for (final i in items) i.path], cut: false);
    setState(_selected.clear);
    showSnack(context, context.l10n.tagCopied(items.length));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, tag = Tags.instance.byId(widget.id);
    if (tag == null) return const Scaffold(); // acabou de ser excluída: a tela já está fechando
    final shown = _shown, selecting = _selected.isNotEmpty;
    final targets = selecting
        ? [
            for (final i in _items!)
              if (_selected.contains(i.path)) i,
          ]
        : shown;
    return PopScope(
      canPop: !selecting && !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        selecting ? setState(_selected.clear) : _closeSearch();
      },
      child: Scaffold(
        appBar: AppBar(
          title: selecting
              ? Text(l.nSelected(_selected.length))
              : _searching
              ? TextField(
                  controller: _search,
                  autofocus: true,
                  decoration: InputDecoration(hintText: l.searchIn(tag.name), filled: false, border: InputBorder.none),
                  onChanged: (_) => setState(() {}),
                )
              : Row(
                  children: [
                    TagDot(tag.color, size: 16),
                    const SizedBox(width: 12),
                    Flexible(child: Text(tag.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ],
                ),
          actions: selecting
              ? [
                  IconButton(
                    tooltip: l.tags,
                    icon: const LineIcon(Icons.sell_rounded),
                    onPressed: () async {
                      if (await showTagSheet(context, _selected.toList()) && mounted) setState(_selected.clear);
                    },
                  ),
                  IconButton(tooltip: l.tagTakeOff, icon: const LineIcon(Icons.label_off_rounded), onPressed: _untag),
                  IconButton(
                    tooltip: l.delete,
                    icon: const LineIcon(Icons.delete_outline_rounded),
                    onPressed: () => deleteFlow(context, _selected.toList()),
                  ),
                ]
              : _searching
              ? [IconButton(tooltip: l.clear, icon: const LineIcon(Icons.close_rounded), onPressed: _closeSearch)]
              : [
                  IconButton(
                    tooltip: l.browserSearch,
                    icon: const LineIcon(Icons.search_rounded),
                    onPressed: () => setState(() => _searching = true),
                  ),
                  PopupMenuButton<VoidCallback>(
                    tooltip: l.browserOptions,
                    icon: const LineIcon(Icons.more_vert_rounded),
                    onSelected: (f) => f(),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: () => showTagEditor(context, tag: tag),
                        child: Text(l.tagEdit),
                      ),
                      if (shown.isNotEmpty)
                        PopupMenuItem(
                          value: () => setState(() => _selected.addAll(shown.map((i) => i.path))),
                          child: Text(l.analysisSelectAll),
                        ),
                      PopupMenuItem(
                        value: () async {
                          final nav = Navigator.of(context);
                          if (await deleteTagFlow(context, tag)) nav.pop();
                        },
                        child: Text(l.tagDelete),
                      ),
                    ],
                  ),
                ],
        ),
        bottomNavigationBar: targets.isEmpty ? null : _buttons(targets),
        body: _body(shown, targets),
      ),
    );
  }

  Widget _buttons(List<AnalysisItem> targets) {
    final l = context.l10n;
    Widget button(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: const StadiumBorder(),
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          foregroundColor: Theme.of(context).colorScheme.onSurface,
        ),
        onPressed: onTap,
        icon: LineIcon(icon, size: 20),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          spacing: 12,
          children: [
            button(Icons.share_rounded, l.share, () => shareEntries(targets.map(_entry).toList(), context: context)),
            button(Icons.copy_rounded, _selected.isEmpty ? l.tagCopyAll : l.copy, () => _copy(targets)),
          ],
        ),
      ),
    );
  }

  Widget _body(List<AnalysisItem> shown, List<AnalysisItem> targets) {
    final l = context.l10n;
    if (_items == null) return const SizedBox.shrink(); // vem num instante
    if (_items!.isEmpty) {
      return EmptyState(icon: Icons.sell_rounded, title: l.tagEmpty, message: l.tagEmptyHint);
    }
    if (shown.isEmpty) return EmptyState(icon: Icons.search_off_rounded, title: l.analysisNothingFound);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Text(
            '${l.nItems(targets.length)} · ${formatBytes(_bytes(targets))}',
            style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
        Expanded(
          child: DragSelect<String>(
            selected: _selected,
            keyAt: (i) => i < shown.length ? shown[i].path : null,
            onChanged: (next) => setState(
              () => _selected
                ..clear()
                ..addAll(next),
            ),
            child: ListView.builder(
              itemCount: shown.length,
              itemExtent: 56 * MediaQuery.textScalerOf(context).scale(14) / 14,
              itemBuilder: (_, i) {
                final item = shown[i], e = _entry(item);
                return DragSelectItem(
                  index: i,
                  builder: (context, hold) => EntryListTile(
                    entry: e,
                    place: AppState.instance.displayName(parentOf(item.path)),
                    selected: _selected.contains(item.path),
                    selecting: _selected.isNotEmpty,
                    onTap: () => _open(item),
                    onLongPress: hold,
                    onMenu: () => showEntryMenu(context, e),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
