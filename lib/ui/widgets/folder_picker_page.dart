import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import 'common.dart';

/// Escolhe uma pasta navegando pelo armazenamento (Copiar para…, Mover para…, destino de backup).
Future<String?> pickFolder(BuildContext context, {required String title, String? start, String ok = 'Escolher'}) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _FolderPicker(title: title, start: start ?? AppState.instance.home, ok: ok),
      ),
    );

class _FolderPicker extends StatefulWidget {
  const _FolderPicker({required this.title, required this.start, required this.ok});
  final String title, start, ok;

  @override
  State<_FolderPicker> createState() => _FolderPickerState();
}

class _FolderPickerState extends State<_FolderPicker> {
  late String _dir = widget.start;
  List<FsEntry>? _dirs;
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
      final dirs = all.where((e) => e.isDir).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (mounted) setState(() => _dirs = dirs);
    } on FileSystemException {
      if (mounted) setState(() => _error = 'Sem permissão para abrir esta pasta.');
    }
  }

  void _go(String dir) {
    _dir = dir;
    _load();
  }

  Future<void> _newFolder() async {
    final name = await promptText(context, 'Nova pasta', validate: validateName, ok: 'Criar');
    if (name == null) return;
    try {
      _go(await createFolder(_dir, name));
    } on FileSystemException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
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
            IconButton(tooltip: 'Nova pasta', icon: const Icon(Icons.create_new_folder_rounded), onPressed: _newFolder),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.pop(context, _dir),
          icon: const Icon(Icons.check_rounded),
          label: Text(widget.ok),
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
                            leading: const Icon(Icons.arrow_upward_rounded),
                            title: const Text('..'),
                            onTap: () => _go(parentOf(_dir)),
                          ),
                        for (final d in dirs)
                          ListTile(
                            leading: FileIcon(path: d.path, isDir: true, size: 36),
                            title: Text(d.name),
                            onTap: () => _go(d.path),
                          ),
                        if (dirs.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: Text('Nenhuma subpasta')),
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
