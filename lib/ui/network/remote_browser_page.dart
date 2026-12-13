import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../../network/remote_fs.dart';
import '../../network/sftp_webdav.dart';
import '../browser/browser_controller.dart';
import '../browser/entry_actions.dart' show openExternally;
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
  // Arquivos abertos em outro app: cópia local -> (data de modificação ao abrir, pasta remota).
  final _edited = <String, (DateTime, String)>{};
  late final _lifecycle = AppLifecycleListener(onResume: _checkEdited);

  @override
  void initState() {
    super.initState();
    _lifecycle; // começa a ouvir a volta ao app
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
    _lifecycle.dispose();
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
      if (mounted) showSnack(context, context.l10n.netErrorWith('$e'));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _download(RemoteEntry e) async {
    final dir = BrowserController.instance.tab.path;
    await _busyRun(() => widget.fs.download(e, dir), context.l10n.netDownloadedTo(dir));
    BrowserController.instance.refresh();
  }

  /// Baixa para uma pasta temporária (nome original, sem " (1)") e abre no app do sistema.
  Future<void> _openRemote(RemoteEntry e) async {
    final l10n = context.l10n;
    final tmp = await Directory(joinPath((await getTemporaryDirectory()).path, 'remote_open')).create(recursive: true);
    final dir = (await tmp.createTemp('f')).path;
    final local = joinPath(dir, e.name);
    var ok = false;
    await _busyRun(() async {
      await widget.fs.download(e, dir);
      ok = true;
    }, l10n.netOpeningName(e.name));
    if (!ok || !mounted) return;
    // O Drive cria um arquivo novo a cada envio (duplicaria): só os servidores que sobrescrevem pelo nome.
    if (AppState.instance.settings.syncEdited &&
        // Drive cria uma cópia a cada envio; no SMB não confirmamos que regravar trunca o arquivo antigo.
        !{RemoteKind.gdrive, RemoteKind.smb}.contains(widget.server.kind)) {
      _edited[local] = (await File(local).lastModified(), remoteParent(e.path));
    }
    if (mounted) await openExternally(context, local);
  }

  /// Voltou ao app: pergunta se envia de volta o que foi alterado no outro app.
  Future<void> _checkEdited() async {
    if (!AppState.instance.settings.syncEdited) return;
    for (final MapEntry(key: local, value: (opened, remoteDir)) in [..._edited.entries]) {
      DateTime now;
      try {
        now = await File(local).lastModified();
      } on FileSystemException {
        _edited.remove(local); // a cópia sumiu (limpeza de cache)
        continue;
      }
      if (now == opened || !mounted) continue;
      _edited[local] = (now, remoteDir); // não pergunta de novo pela mesma versão
      final l10n = context.l10n;
      final send = await confirm(
        context,
        l10n.netFileChangedTitle,
        l10n.netFileChangedMessage(baseName(local), remoteDir),
        ok: l10n.netUpload,
      );
      if (!send || !mounted) continue;
      await _busyRun(() => widget.fs.upload(local, remoteDir), l10n.netNewVersionSent);
      if (remoteDir == _path) _load();
    }
  }

  Future<void> _uploadClipboard() async {
    final clip = AppState.instance.clipboard;
    if (clip == null) {
      showSnack(context, context.l10n.netCopyFirst);
      return;
    }
    await _busyRun(() async {
      for (final p in clip.paths) {
        await widget.fs.upload(p, _path);
      }
    }, context.l10n.netFilesUploaded(clip.paths.length));
    _load();
  }

  Future<void> _mkdir() async {
    final l10n = context.l10n;
    final name = await promptText(context, l10n.netNewRemoteFolder, ok: l10n.netCreate);
    if (name == null || name.isEmpty) return;
    await _busyRun(() => widget.fs.mkdir(remoteJoin(_path, name)), l10n.netFolderCreated);
    _load();
  }

  Future<void> _rename(RemoteEntry e) async {
    final l10n = context.l10n;
    final taken = {for (final x in _entries ?? const <RemoteEntry>[]) x.name};
    final name = await promptText(
      context,
      l10n.rename,
      initial: e.name,
      ok: l10n.rename,
      validate: (v) => v.trim().isEmpty || v.contains('/') || v.contains(r'\')
          ? l10n.coreNameInvalid
          : v.trim() != e.name && taken.contains(v.trim())
          ? l10n.coreNameExists
          : null,
    );
    if (name == null || name == e.name) return; // promptText já devolve sem espaços nas pontas
    await _busyRun(() => widget.fs.rename(e, name), l10n.netRenamed);
    _load();
  }

  Future<void> _delete(RemoteEntry e) async {
    final l10n = context.l10n;
    if (!await confirm(context, l10n.netDeleteRemoteTitle, e.name, ok: l10n.delete, destructive: true)) return;
    await _busyRun(() => widget.fs.delete(e), l10n.netDeleted);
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
              IconButton(
                tooltip: context.l10n.commonNewFolder,
                icon: const Icon(Icons.create_new_folder_rounded),
                onPressed: _mkdir,
              ),
              IconButton(
                tooltip: context.l10n.netUploadCopied,
                icon: const Icon(Icons.upload_rounded),
                onPressed: _uploadClipboard,
              ),
              IconButton(
                tooltip: context.l10n.netSyncWithOpen,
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
                title: context.l10n.netServerError,
                message: _error,
                action: FilledButton.tonal(onPressed: _load, child: Text(context.l10n.retry)),
              )
            : entries == null
            ? const Center(child: CircularProgressIndicator())
            : entries.isEmpty
            ? EmptyState(icon: Icons.folder_open_rounded, title: context.l10n.commonEmptyFolder)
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
                        onSelected: (v) => switch (v) {
                          'open' => _openRemote(e),
                          'dl' => _download(e),
                          'ren' => _rename(e),
                          _ => _delete(e),
                        },
                        itemBuilder: (_) => [
                          if (!e.isDir) PopupMenuItem(value: 'open', child: Text(context.l10n.netOpenInOther)),
                          if (!e.isDir) PopupMenuItem(value: 'dl', child: Text(context.l10n.netDownload)),
                          // Na raiz do SMB os itens são compartilhamentos; S3 só renomeia arquivos.
                          if (!(widget.server.kind == RemoteKind.smb && _path == '/') &&
                              !(widget.server.kind == RemoteKind.s3 && e.isDir))
                            PopupMenuItem(value: 'ren', child: Text(context.l10n.rename)),
                          PopupMenuItem(value: 'del', child: Text(context.l10n.delete)),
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
