import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../network/remote_fs.dart';
import '../../network/sftp_webdav.dart';
import '../browser/browser_controller.dart';
import '../widgets/common.dart';
import 'sync_dialog.dart';

/// Navega num servidor FTP/SMB. Baixar salva na pasta aberta em Arquivos; enviar manda os
/// itens copiados/recortados no app para a pasta remota atual.
class RemoteBrowserPage extends StatefulWidget {
  const RemoteBrowserPage({super.key, required this.server, required this.fs});
  final RemoteServer server;
  final RemoteFs fs;

  @override
  State<RemoteBrowserPage> createState() => _RemoteBrowserPageState();
}

class _RemoteBrowserPageState extends State<RemoteBrowserPage> {
  String _path = '/';
  final List<String> _history = [];
  List<RemoteEntry>? _entries;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// SFTP abre na pasta do usuário (como o terminal); "voltar" ainda leva até a raiz.
  Future<void> _start() async {
    final fs = widget.fs;
    if (fs is SftpFs) {
      try {
        final home = await fs.home();
        if (home.startsWith('/') && home != '/') {
          _history.add('/');
          _path = home;
        }
      } on Object {
        // Servidor sem realpath: fica na raiz.
      }
    }
    if (mounted) _load();
  }

  @override
  void dispose() {
    widget.fs.close();
    super.dispose();
  }

  int _loadId = 0; // navegação rápida: uma listagem antiga não pode sobrescrever a nova

  Future<void> _load() async {
    final id = ++_loadId;
    setState(() {
      _entries = null;
      _error = null;
    });
    try {
      final list = await widget.fs.list(_path);
      list.sort(
        (a, b) => a.isDir != b.isDir ? (a.isDir ? -1 : 1) : a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      if (mounted && id == _loadId) setState(() => _entries = list);
    } on Object catch (e) {
      if (mounted && id == _loadId) setState(() => _error = '$e');
    }
  }

  void _open(String path) {
    _history.add(_path);
    _path = path;
    _load();
  }

  Future<void> _busyRun(Future<void> Function() op, String done) async {
    setState(() => _busy = true);
    try {
      await op();
      if (mounted) showSnack(context, done);
    } on Object catch (e) {
      if (mounted) showSnack(context, 'Erro: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _download(RemoteEntry e) async {
    final dir = BrowserController.instance.tab.path;
    await _busyRun(() => widget.fs.download(e, dir), 'Baixado em $dir');
    BrowserController.instance.refresh();
  }

  Future<void> _uploadClipboard() async {
    final clip = AppState.instance.clipboard;
    if (clip == null) {
      showSnack(context, 'Copie arquivos na aba Arquivos e volte aqui para enviar.');
      return;
    }
    await _busyRun(() async {
      for (final p in clip.paths) {
        await widget.fs.upload(p, _path);
      }
    }, '${plural(clip.paths.length, 'arquivo', 'arquivos')} enviados');
    _load();
  }

  Future<void> _mkdir() async {
    final name = await promptText(context, 'Nova pasta remota', ok: 'Criar');
    if (name == null || name.isEmpty) return;
    await _busyRun(() => widget.fs.mkdir(remoteJoin(_path, name)), 'Pasta criada');
    _load();
  }

  Future<void> _delete(RemoteEntry e) async {
    if (!await confirm(context, 'Excluir no servidor?', e.name, ok: 'Excluir', destructive: true)) return;
    await _busyRun(() => widget.fs.delete(e), 'Excluído');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    return PopScope(
      canPop: _history.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _history.isEmpty) return;
        _path = _history.removeLast();
        _load();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.server.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              Text(_path, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
          actions: [
            if (_path != '/' || widget.server.kind != RemoteKind.smb) ...[
              // na raiz do SMB só há compartilhamentos
              IconButton(tooltip: 'Nova pasta', icon: const Icon(Icons.create_new_folder_rounded), onPressed: _mkdir),
              IconButton(
                tooltip: 'Enviar copiados',
                icon: const Icon(Icons.upload_rounded),
                onPressed: _uploadClipboard,
              ),
              IconButton(
                tooltip: 'Sincronizar com a pasta aberta em Arquivos',
                icon: const Icon(Icons.sync_rounded),
                onPressed: () async {
                  await syncFlow(context, widget.fs, _path);
                  _load();
                },
              ),
            ],
          ],
          bottom: _busy
              ? const PreferredSize(preferredSize: Size.fromHeight(4), child: LinearProgressIndicator())
              : null,
        ),
        body: _error != null
            ? EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Erro no servidor',
                message: _error,
                action: FilledButton.tonal(onPressed: _load, child: const Text('Tentar de novo')),
              )
            : entries == null
            ? const Center(child: CircularProgressIndicator())
            : entries.isEmpty
            ? const EmptyState(icon: Icons.folder_open_rounded, title: 'Pasta vazia')
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    return ListTile(
                      leading: FileIcon(path: e.name, isDir: e.isDir, size: 40),
                      title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        [
                          if (!e.isDir) formatBytes(e.size),
                          if (e.modified != null) formatRelativeDate(e.modified!),
                        ].join(' • '),
                      ),
                      onTap: e.isDir ? () => _open(e.path) : () => _download(e),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) => v == 'dl' ? _download(e) : _delete(e),
                        itemBuilder: (_) => [
                          if (!e.isDir) const PopupMenuItem(value: 'dl', child: Text('Baixar')),
                          const PopupMenuItem(value: 'del', child: Text('Excluir')),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
