import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import 'code_languages.dart';
import '../widgets/line_icon.dart';

/// Pasta do projeto e arquivos abertos em abas, como no VS Code/Acode. Vale enquanto o app está aberto.
abstract final class EditorSession {
  static String? root;
  static final open = <String>[];

  static void opened(String path) {
    root ??= parentOf(path);
    if (!open.contains(path)) open.add(path);
  }
}

const _skipDirs = {'.git', 'node_modules', 'build', '.dart_tool', '.gradle', '.idea', '__pycache__'};
const _maxSearchBytes = 1024 * 1024; // arquivo maior que isso fica fora da busca

bool isEditableText(String path) {
  final ext = extensionOf(path);
  return languageFor(ext) != null || FileKind.textExts.contains(ext);
}

/// Arquivos de texto do projeto, sem pastas ocultas e de build.
/// shortcut: para em [max] arquivos; projeto gigante fica com os primeiros.
Future<List<String>> projectFiles(String root, {int max = 5000}) async {
  final out = <String>[];
  Future<void> walk(String dir) async {
    final List<FileSystemEntity> items;
    try {
      items = await Directory(dir).list(followLinks: false).toList();
    } on FileSystemException {
      return;
    }
    items.sort((a, b) => compareNames(a.path, b.path));
    for (final e in items) {
      if (out.length >= max) return;
      final name = baseName(e.path);
      if (e is Directory) {
        if (!name.startsWith('.') && !_skipDirs.contains(name)) await walk(e.path);
      } else if (e is File && isEditableText(e.path)) {
        out.add(e.path);
      }
    }
  }

  await walk(root);
  return out;
}

typedef SearchHit = ({String path, int line, String text});

/// Busca [query] em todos os arquivos de texto do projeto (Ctrl+Shift+F do VS Code).
Future<List<SearchHit>> searchInFiles(String root, String query, {int maxHits = 500}) async {
  final hits = <SearchHit>[];
  if (query.isEmpty) return hits;
  final q = query.toLowerCase();
  for (final path in await projectFiles(root)) {
    try {
      final f = File(path);
      if (await f.length() > _maxSearchBytes) continue;
      final lines = (await f.readAsString()).split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].toLowerCase().contains(q)) continue;
        hits.add((path: path, line: i, text: lines[i].trim()));
        if (hits.length >= maxHits) return hits;
      }
    } on FileSystemException {
      continue;
    } on FormatException {
      continue; // não é UTF-8
    }
  }
  return hits;
}

/// Gaveta com a árvore da pasta do projeto.
class ProjectDrawer extends StatefulWidget {
  const ProjectDrawer({super.key, required this.current, required this.onOpen, required this.onSearch});
  final String current;
  final ValueChanged<String> onOpen;
  final VoidCallback onSearch;

  @override
  State<ProjectDrawer> createState() => _ProjectDrawerState();
}

class _ProjectDrawerState extends State<ProjectDrawer> {
  String get _root => EditorSession.root ?? parentOf(widget.current);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            ListTile(
              leading: const LineIcon(Icons.folder_open_rounded),
              title: Text(baseName(_root), maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(l.editorProject),
              trailing: IconButton(
                tooltip: l.editorParentFolder,
                icon: const LineIcon(Icons.drive_folder_upload_rounded),
                onPressed: parentOf(_root) == _root ? null : () => setState(() => EditorSession.root = parentOf(_root)),
              ),
            ),
            ListTile(
              dense: true,
              leading: const LineIcon(Icons.manage_search_rounded),
              title: Text(l.editorSearchInFiles),
              onTap: widget.onSearch,
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                children: [_Folder(key: ValueKey(_root), path: _root, current: widget.current, onOpen: widget.onOpen)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Folder extends StatelessWidget {
  const _Folder({super.key, required this.path, required this.current, required this.onOpen, this.depth = 0});
  final String path, current;
  final ValueChanged<String> onOpen;
  final int depth;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<FileSystemEntity>>(
      future: Directory(path).list(followLinks: false).toList().catchError((_) => <FileSystemEntity>[]),
      builder: (context, snap) {
        final items = [...?snap.data]
          ..removeWhere((e) => baseName(e.path).startsWith('.'))
          ..sort((a, b) {
            final d = (b is Directory ? 1 : 0) - (a is Directory ? 1 : 0); // pastas primeiro
            return d != 0 ? d : compareNames(baseName(a.path), baseName(b.path));
          });
        final pad = EdgeInsets.only(left: 12.0 + depth * 14, right: 8);
        return Column(
          children: [
            for (final e in items)
              if (e is Directory)
                ExpansionTile(
                  tilePadding: pad,
                  dense: true,
                  leading: const LineIcon(Icons.folder_rounded, size: 20),
                  title: Text(baseName(e.path), maxLines: 1, overflow: TextOverflow.ellipsis),
                  // Só lista o conteúdo quando abre: node_modules não pesa enquanto fechado.
                  children: [_Folder(path: e.path, current: current, onOpen: onOpen, depth: depth + 1)],
                )
              else
                ListTile(
                  contentPadding: pad,
                  dense: true,
                  selected: e.path == current,
                  leading: FileIcon(path: e.path, isDir: false, size: 20),
                  title: Text(baseName(e.path), maxLines: 1, overflow: TextOverflow.ellipsis),
                  enabled: isEditableText(e.path),
                  onTap: () => onOpen(e.path),
                ),
          ],
        );
      },
    );
  }
}

/// Abas dos arquivos abertos; aparecem com dois ou mais.
class EditorTabs extends StatelessWidget {
  const EditorTabs({super.key, required this.current, required this.onSwitch, required this.onClose});
  final String current;
  final ValueChanged<String> onSwitch, onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final p in EditorSession.open)
            InkWell(
              onTap: p == current ? null : () => onSwitch(p),
              child: Container(
                padding: const EdgeInsets.only(left: 12),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: p == current ? scheme.primary : Colors.transparent, width: 2),
                  ),
                ),
                child: Row(
                  children: [
                    Text(baseName(p), style: TextStyle(color: p == current ? scheme.primary : null)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      tooltip: context.l10n.editorCloseTab,
                      icon: const LineIcon(Icons.close_rounded),
                      onPressed: () => onClose(p),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Ctrl+P: escolher um arquivo do projeto digitando parte do nome.
Future<String?> showQuickOpen(BuildContext context, String root) async {
  final files = await projectFiles(root);
  if (!context.mounted) return null;
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _FilterSheet<String>(
      hint: ctx.l10n.editorQuickOpen,
      search: (q) async => [
        for (final f in files)
          if (f.substring(root.length).toLowerCase().contains(q.toLowerCase())) f,
      ].take(200).toList(),
      tile: (ctx, f) => ListTile(
        dense: true,
        leading: FileIcon(path: f, isDir: false, size: 24),
        title: Text(baseName(f)),
        subtitle: Text(parentOf(f).substring(root.length.clamp(0, parentOf(f).length)), maxLines: 1),
        onTap: () => Navigator.pop(ctx, f),
      ),
    ),
  );
}

/// Ctrl+Shift+F: buscar um texto em todos os arquivos do projeto.
Future<SearchHit?> showSearchInFiles(BuildContext context, String root) {
  return showModalBottomSheet<SearchHit>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _FilterSheet<SearchHit>(
      hint: ctx.l10n.editorSearchInFiles,
      submitOnly: true,
      search: (q) => searchInFiles(root, q),
      tile: (ctx, h) => ListTile(
        dense: true,
        title: Text(
          h.text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontFamily: 'monospace'),
        ),
        subtitle: Text('${baseName(h.path)}:${h.line + 1}'),
        onTap: () => Navigator.pop(ctx, h),
      ),
    ),
  );
}

class _FilterSheet<T> extends StatefulWidget {
  const _FilterSheet({required this.hint, required this.search, required this.tile, this.submitOnly = false});
  final String hint;
  final Future<List<T>> Function(String) search;
  final Widget Function(BuildContext, T) tile;
  final bool submitOnly; // busca em arquivos é pesada: só ao confirmar

  @override
  State<_FilterSheet<T>> createState() => _FilterSheetState<T>();
}

class _FilterSheetState<T> extends State<_FilterSheet<T>> {
  List<T>? _items;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (!widget.submitOnly) _run('');
  }

  Future<void> _run(String q) async {
    setState(() => _busy = true);
    final r = await widget.search(q);
    if (!mounted) return;
    setState(() {
      _items = r;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(hintText: widget.hint, prefixIcon: const LineIcon(Icons.search_rounded)),
                textInputAction: TextInputAction.search,
                onChanged: widget.submitOnly ? null : _run,
                onSubmitted: _run,
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
            Expanded(
              child: items == null
                  ? const SizedBox()
                  : items.isEmpty
                  ? Center(child: Text(context.l10n.editorNoMatches))
                  : ListView.builder(itemCount: items.length, itemBuilder: (ctx, i) => widget.tile(ctx, items[i])),
            ),
          ],
        ),
      ),
    );
  }
}
