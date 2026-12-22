import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import 'common.dart';
import '../../l10n/l10n.dart';
import 'line_icon.dart';

/// Escolhe uma pasta navegando pelo armazenamento (Copiar para…, Mover para…, destino de backup).
Future<String?> pickFolder(BuildContext context, {required String title, String? start, String? ok}) =>
    Navigator.of(context)
        .push<Object>(
          MaterialPageRoute(
            builder: (_) => _FolderPicker(
              title: title,
              start: start ?? AppState.instance.home,
              ok: ok ?? context.l10n.commonChoose,
            ),
          ),
        )
        .then((v) => v as String?);

/// Mesmo navegador de pastas, mas listando também os arquivos aceitos por [accept] (seletor do
/// GET_CONTENT de outros apps). Devolve os caminhos escolhidos, ou null se cancelou.
Future<List<String>?> pickFilesInFolders(
  BuildContext context, {
  required String title,
  required bool Function(String path) accept,
  bool multiple = false,
  String? start,
}) => Navigator.of(context)
    .push<Object>(
      MaterialPageRoute(
        builder: (_) => _FolderPicker(
          title: title,
          start: start ?? AppState.instance.home,
          ok: context.l10n.commonUse,
          accept: accept,
          multiple: multiple,
        ),
      ),
    )
    .then((v) => v as List<String>?);

class _FolderPicker extends StatefulWidget {
  const _FolderPicker({required this.title, required this.start, required this.ok, this.accept, this.multiple = false});
  final String title, start, ok;
  final bool Function(String path)? accept; // não nulo = modo arquivos
  final bool multiple;

  @override
  State<_FolderPicker> createState() => _FolderPickerState();
}

class _FolderPickerState extends State<_FolderPicker> {
  late String _dir = widget.start;
  List<FsEntry>? _dirs;
  List<FsEntry> _files = const [];
  final _chosen = <String>[];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _dirs = null;
      _error = null;
    });
    try {
      final all = await listDirectory(_dir, showHidden: AppState.instance.settings.showHidden);
      int byName(FsEntry a, FsEntry b) => compareNames(a.name, b.name);
      final dirs = all.where((e) => e.isDir).toList()..sort(byName);
      final accept = widget.accept;
      final files = accept == null
          ? <FsEntry>[]
          : (all.where((e) => !e.isDir && accept(e.path)).toList()..sort(byName));
      if (mounted) {
        setState(() {
          _dirs = dirs;
          _files = files;
        });
      }
    } on FileSystemException {
      if (mounted) setState(() => _error = context.l10n.commonNoFolderPermission);
    }
  }

  void _go(String dir) {
    _dir = dir;
    _load();
  }

  Future<void> _newFolder() async {
    final name = await promptText(
      context,
      context.l10n.commonNewFolder,
      validate: validateName,
      ok: context.l10n.commonCreate,
    );
    if (name == null) return;
    try {
      _go(await createFolder(_dir, name));
    } on FileSystemException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  void _tapFile(String path) {
    if (!widget.multiple) return Navigator.pop(context, [path]);
    setState(() => _chosen.contains(path) ? _chosen.remove(path) : _chosen.add(path));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final fileMode = widget.accept != null;
    final dirs = _dirs;
    final canUp = parentOf(_dir) != _dir;
    return PopScope(
      canPop: !canUp || _dir == widget.start,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(parentOf(_dir));
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title),
              Text(app.friendlyPath(_dir), style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          actions: [
            IconButton(
              tooltip: context.l10n.commonNewFolder,
              icon: const LineIcon(Icons.create_new_folder_rounded),
              onPressed: _newFolder,
            ),
          ],
        ),
        floatingActionButton: !fileMode
            ? FloatingActionButton.extended(
                onPressed: () => Navigator.pop(context, _dir),
                icon: const LineIcon(Icons.check_rounded),
                label: Text(widget.ok),
              )
            : _chosen.isEmpty
            ? null
            : FloatingActionButton.extended(
                onPressed: () => Navigator.pop(context, List<String>.of(_chosen)),
                icon: const LineIcon(Icons.check_rounded),
                label: Text(context.l10n.commonLabelWithCount(_chosen.length, widget.ok)),
              ),
        body: Column(
          children: [
            if (app.volumes.length > 1)
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  children: [
                    for (final v in app.volumes)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(v.label),
                          selected: isWithin(v.path, _dir),
                          onSelected: (_) => _go(v.path),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: _error != null
                  ? EmptyState(icon: Icons.lock_rounded, title: _error!)
                  : dirs == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 96),
                      children: [
                        if (canUp)
                          ListTile(
                            leading: const LineIcon(Icons.arrow_upward_rounded),
                            title: const Text('..'),
                            onTap: () => _go(parentOf(_dir)),
                          ),
                        for (final d in dirs)
                          ListTile(
                            leading: FileIcon(path: d.path, isDir: true, size: 36),
                            title: Text(d.name),
                            onTap: () => _go(d.path),
                          ),
                        for (final f in _files)
                          ListTile(
                            leading: FileIcon(path: f.path, isDir: false, size: 36),
                            title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(formatBytes(f.size)),
                            selected: _chosen.contains(f.path),
                            trailing: widget.multiple
                                ? Checkbox(value: _chosen.contains(f.path), onChanged: (_) => _tapFile(f.path))
                                : null,
                            onTap: () => _tapFile(f.path),
                          ),
                        if (dirs.isEmpty && _files.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Center(
                              child: Text(fileMode ? context.l10n.commonEmptyFolder : context.l10n.commonNoSubfolders),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
