import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/platform_bridge.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/transfer.dart';
import '../../l10n/l10n.dart';
import '../../network/net_util.dart' show networkErrorText;
import '../../network/drive_fs.dart';
import '../../network/isolate_fs.dart';
import '../../network/remote_fs.dart';
import '../../network/remote_stream.dart';
import '../../network/remote_transfer.dart';
import '../../network/sftp_webdav.dart';
import '../browser/browser_controller.dart';
import '../browser/browser_widgets.dart' show Breadcrumbs;
import '../browser/entry_actions.dart' show askConflictPolicy, openExternally;
import '../tasks_panel.dart';
import '../viewers/document_viewer_page.dart' show previewPhotos;
import '../viewers/media_player.dart';
import '../viewers/remote_image_page.dart';
import '../viewers/video_page.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import 'sync_dialog.dart';
import '../widgets/line_icon.dart';
import '../widgets/drag_select.dart';

/// Navega num servidor. Baixar e enviar (arquivos ou pastas) rodam em segundo plano, em outra conexão
/// ([RemoteTransferTask]): dá para continuar navegando ou sair da tela.
class RemoteBrowserPage extends StatefulWidget {
  const RemoteBrowserPage({super.key, required this.server, required this.fs, required this.password});
  final RemoteServer server;
  final RemoteFs fs;
  final String password; // para as conexões das transferências

  @override
  State<RemoteBrowserPage> createState() => _RemoteBrowserPageState();
}

class _RemoteBrowserPageState extends State<RemoteBrowserPage> {
  String _path = '/';
  final List<String> _history = [];
  List<RemoteEntry>? _entries;
  String? _error;
  bool _busy = false;
  final _selected = <String>{};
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
    _closeStreams();
    super.dispose();
  }

  int _loadId = 0; // navegação rápida: uma listagem antiga não pode sobrescrever a nova

  Future<void> _load() async {
    final id = ++_loadId;
    setState(() {
      _entries = null;
      _error = null;
      _selected.clear();
    });
    try {
      final list = await widget.fs.list(_path);
      list.sort((a, b) => a.isDir != b.isDir ? (a.isDir ? -1 : 1) : compareNames(a.name, b.name));
      if (mounted && id == _loadId) setState(() => _entries = list);
    } on Object catch (e) {
      if (mounted && id == _loadId) setState(() => _error = networkErrorText(e));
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
      if (mounted) showSnack(context, context.l10n.netErrorWith(networkErrorText(e)));
    }
    if (mounted) setState(() => _busy = false);
  }

  List<RemoteEntry> get _selection => [
    for (final e in _entries ?? const <RemoteEntry>[])
      if (_selected.contains(e.path)) e,
  ];

  /// Conexão nova para uma transferência. Sem perguntas: a identidade SSH já foi confirmada ao entrar.
  Future<RemoteFs> _connect() {
    final s = widget.server;
    final known = AppState.instance.knownHosts[s.hostPort];
    if (s.kind == RemoteKind.sftp) return IsolateFs.connect(s, widget.password, hostKey: known);
    return RemoteFs.connect(s, widget.password, checkHostKey: (fp) => fp == known);
  }

  Future<void> _download(List<RemoteEntry> entries) async {
    final dir = await pickFolder(
      context,
      title: context.l10n.netDownloadTo,
      start: BrowserController.instance.tab.path,
      ok: context.l10n.netDownloadHere,
    );
    if (dir == null || !mounted) return;
    final names = {for (final e in await listDirectory(dir, showHidden: true)) e.name};
    final policy = await _policyFor(entries.where((e) => names.contains(e.name)).length);
    if (policy == null) return;
    setState(_selected.clear);
    AppState.instance.startTask(
      RemoteTransferTask.download(connect: _connect, entries: entries, targetDir: dir, policy: policy),
    );
  }

  Future<ConflictPolicy?> _policyFor(int conflicts) async {
    if (!mounted) return null;
    return conflicts == 0 ? ConflictPolicy.keepBoth : askConflictPolicy(context, conflicts);
  }

  Future<void> _upload(List<String> paths) async {
    final dir = _path;
    final names = {for (final e in _entries ?? const <RemoteEntry>[]) e.name};
    final policy = await _policyFor(paths.where((p) => names.contains(baseName(p))).length);
    if (policy == null) return;
    final task = RemoteTransferTask.upload(connect: _connect, sources: paths, targetDir: dir, policy: policy);
    task.addListener(() {
      if (task.finished && mounted && _path == dir) _load();
    });
    AppState.instance.startTask(task);
  }

  /// "Enviar": arquivos, uma pasta inteira ou o que foi copiado no navegador.
  Future<void> _uploadMenu() async {
    final clip = AppState.instance.clipboard;
    final pick = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const LineIcon(Icons.upload_file_rounded),
              title: Text(ctx.l10n.netUploadFiles),
              onTap: () => Navigator.pop(ctx, 'files'),
            ),
            ListTile(
              leading: const LineIcon(Icons.drive_folder_upload_rounded),
              title: Text(ctx.l10n.netUploadFolder),
              onTap: () => Navigator.pop(ctx, 'folder'),
            ),
            if (clip != null)
              ListTile(
                leading: const LineIcon(Icons.content_paste_go_rounded),
                title: Text(ctx.l10n.netUploadCopiedItems),
                subtitle: Text(ctx.l10n.nItems(clip.paths.length)),
                onTap: () => Navigator.pop(ctx, 'clip'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || pick == null) return;
    final start = BrowserController.instance.tab.path;
    final List<String>? paths;
    if (pick == 'files') {
      paths = await pickFilesInFolders(
        context,
        title: context.l10n.netUploadFiles,
        accept: (_) => true,
        multiple: true,
        start: start,
      );
    } else if (pick == 'folder') {
      final dir = await pickFolder(
        context,
        title: context.l10n.netUploadFolder,
        start: start,
        ok: context.l10n.netUploadThis,
      );
      paths = dir == null ? null : [dir];
    } else {
      paths = clip!.paths;
    }
    if (paths != null && paths.isNotEmpty) await _upload(paths);
  }

  /// Baixa para uma pasta temporária (nome original, sem " (1)") e abre no app do sistema.
  // Conexão só do que está aberto por streaming, para não travar a navegação. Guardada como Future: duas imagens
  // pedidas juntas usam a mesma.
  Future<RemoteFs>? _streamFs;
  RemoteStreamServer? _streams;
  static bool _meteredOk = false; // já avisado dos dados móveis desde que o app abriu

  void _closeStreams() {
    _streams?.close().ignore();
    _streamFs?.then((fs) => fs.close()).ignore();
    _streams = _streamFs = null;
  }

  final _thumbs = <String, Future<Uint8List?>>{};

  Widget? _thumb(RemoteEntry e) {
    final fs = widget.fs;
    if (fs is! DriveFs || e.thumb == null || !AppState.instance.settings.thumbnails) return null;
    final icon = FileIcon(path: e.name, isDir: false, size: 40, local: false);
    return FutureBuilder(
      future: _thumbs[e.thumb!] ??= fs.thumbnail(e),
      builder: (_, s) => s.data == null
          ? icon
          : ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                s.data!,
                width: 40,
                height: 40,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => icon,
              ),
            ),
    );
  }

  /// Dá para abrir aqui sem baixar? Documentos do Google não têm tamanho: só exportados.
  bool _canStream(RemoteEntry e) =>
      !e.isDir &&
      e.size > 0 &&
      switch (FileKind.of(e.name)) {
        FileKind.image => !previewPhotos.contains(extensionOf(e.name)) && extensionOf(e.name) != 'svg',
        FileKind.video || FileKind.audio => MediaPlayer.supported,
        _ => false,
      };

  Future<String> _streamUrl(RemoteEntry e) async {
    try {
      final fs = await (_streamFs ??= _connect());
      return fs is IsolateFs
          ? await fs.stream(e)
          : await (_streams ??= RemoteStreamServer(fs as RangeReader)).publish(e);
    } on Object {
      _closeStreams(); // conexão caída: o próximo toque abre outra
      rethrow;
    }
  }

  Future<void> _view(RemoteEntry e) async {
    if (_busy) return;
    try {
      await _openStream(e);
    } finally {
      _closeStreams(); // a próxima abertura usa conexão nova: esta pode cair parada
    }
  }

  Future<void> _openStream(RemoteEntry e) async {
    final l10n = context.l10n;
    if (FileKind.of(e.name) == FileKind.image) {
      final images = [
        for (final s in _entries ?? const <RemoteEntry>[])
          if (_canStream(s) && FileKind.of(s.name) == FileKind.image) s,
      ];
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RemoteImagePage(
            names: [for (final s in images) s.name],
            initial: images.indexOf(e),
            urlOf: (i) => _streamUrl(images[i]),
          ),
        ),
      );
      return;
    }
    if (!_meteredOk && await isMeteredNetwork()) {
      if (!mounted) return;
      if (!await confirm(context, l10n.netStreamMeteredTitle, l10n.netStreamMeteredBody(formatBytes(e.size)))) return;
      _meteredOk = true;
    }
    String? url;
    var seekable = true;
    await _busyRun(() async {
      url = await _streamUrl(e);
      seekable = await canSeek(url!, e.size);
    }, l10n.netOpeningName(e.name));
    if (!seekable && mounted) {
      showSnack(context, l10n.netStreamNoSeek);
      return _download([e]);
    }
    if (url == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VideoPage(path: url!)));
  }

  Future<void> _openRemote(RemoteEntry e) async {
    final l10n = context.l10n;
    final tmp = await Directory(joinPath((await appTempDir()).path, 'remote_open')).create(recursive: true);
    final dir = (await tmp.createTemp('f')).path;
    final local = joinPath(dir, e.name);
    var ok = false;
    await _busyRun(() async {
      await widget.fs.download(e, dir);
      ok = true;
    }, l10n.netOpeningName(e.name));
    if (!ok || !mounted) return;
    // Documentos do Google baixam como .docx/.xlsx: enviar de volta criaria outro arquivo, não uma versão nova.
    final exported = widget.server.kind == RemoteKind.gdrive && e.size == 0;
    if (AppState.instance.settings.syncEdited && !exported) {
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

  Future<void> _delete(List<RemoteEntry> entries) async {
    final what = entries.length == 1 ? entries.single.name : context.l10n.nItems(entries.length);
    final l10n = context.l10n;
    final ok = await confirm(context, l10n.netDeleteRemoteTitle, what, ok: l10n.delete, destructive: true);
    if (!ok || !mounted) return;
    await _busyRun(() async {
      for (final e in entries) {
        await widget.fs.delete(e);
      }
    }, l10n.netDeleted);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    return PopScope(
      canPop: _history.isEmpty && _selected.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selected.isNotEmpty) return setState(_selected.clear);
        if (_history.isEmpty) return;
        _path = _history.removeLast();
        _load();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _selected.isEmpty ? widget.server.title : context.l10n.nSelected(_selected.length),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          actions: [
            if (_selected.isNotEmpty) ...[
              IconButton(
                tooltip: context.l10n.browserSelectAll,
                icon: const LineIcon(Icons.select_all_rounded),
                onPressed: () => setState(() => _selected.addAll([for (final e in entries ?? const []) e.path])),
              ),
              IconButton(
                tooltip: context.l10n.netDownload,
                icon: const LineIcon(Icons.download_rounded),
                onPressed: () => _download(_selection),
              ),
              IconButton(
                tooltip: context.l10n.delete,
                icon: const LineIcon(Icons.delete_outline_rounded),
                onPressed: () => _delete(_selection),
              ),
            ] else if (_path != '/' || widget.server.kind != RemoteKind.smb) ...[
              // na raiz do SMB só há compartilhamentos
              IconButton(
                tooltip: context.l10n.commonNewFolder,
                icon: const LineIcon(Icons.create_new_folder_rounded),
                onPressed: _mkdir,
              ),
              IconButton(
                tooltip: context.l10n.netUpload,
                icon: const LineIcon(Icons.upload_rounded),
                onPressed: _uploadMenu,
              ),
              IconButton(
                tooltip: context.l10n.netSyncWithOpen,
                icon: const LineIcon(Icons.sync_rounded),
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
        bottomNavigationBar: const TasksPanel(),
        body: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Breadcrumbs(
                path: _path,
                volumes: [StorageVolume(path: '/', label: widget.server.title, total: 0, free: 0)],
                // No Windows a trilha vem com "\\"; no servidor o separador é sempre "/".
                onTap: (p) => _open(p.replaceAll(r'\', '/')),
              ),
            ),
            Expanded(child: _list(entries)),
          ],
        ),
      ),
    );
  }

  Widget _list(List<RemoteEntry>? entries) {
    return _error != null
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
            child: DragSelect<String>(
              selected: _selected,
              keyAt: (i) => i < entries.length ? entries[i].path : null,
              onChanged: (next) => setState(
                () => _selected
                  ..clear()
                  ..addAll(next),
              ),
              child: ListView.builder(
                itemCount: entries.length,
                itemBuilder: (_, i) {
                  final e = entries[i];
                  final selected = _selected.contains(e.path);
                  void toggle() => setState(() => selected ? _selected.remove(e.path) : _selected.add(e.path));
                  return DragSelectItem(
                    index: i,
                    builder: (context, hold) => ListTile(
                      selected: selected,
                      onLongPress: hold,
                      leading: _thumb(e) ?? FileIcon(path: e.name, isDir: e.isDir, size: 40, local: false),
                      title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        [
                          if (!e.isDir) formatBytes(e.size),
                          if (e.modified != null) formatRelativeDate(e.modified!),
                        ].join(' · '),
                      ),
                      onTap: _selected.isNotEmpty
                          ? toggle
                          : e.isDir
                          ? () => _open(e.path)
                          : _canStream(e)
                          ? () => _view(e)
                          : () => _download([e]),
                      trailing: _selected.isNotEmpty
                          ? LineIcon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded)
                          : PopupMenuButton<String>(
                              onSelected: (v) => switch (v) {
                                'open' => _openRemote(e),
                                'dl' => _download([e]),
                                'ren' => _rename(e),
                                _ => _delete([e]),
                              },
                              itemBuilder: (_) => [
                                if (!e.isDir) PopupMenuItem(value: 'open', child: Text(context.l10n.netOpenInOther)),
                                PopupMenuItem(value: 'dl', child: Text(context.l10n.netDownload)),
                                // Na raiz do SMB os itens são compartilhamentos; S3 só renomeia arquivos.
                                if (!(widget.server.kind == RemoteKind.smb && _path == '/') &&
                                    !(widget.server.kind == RemoteKind.s3 && e.isDir))
                                  PopupMenuItem(value: 'ren', child: Text(context.l10n.rename)),
                                PopupMenuItem(value: 'del', child: Text(context.l10n.delete)),
                              ],
                            ),
                    ),
                  );
                },
              ),
            ),
          );
  }
}
