import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/transfer.dart';
import '../../network/remote_fs.dart';
import '../../network/remote_transfer.dart';
import '../../network/sftp_webdav.dart';
import '../browser/browser_controller.dart';
import '../browser/entry_actions.dart' show askConflictPolicy, openExternally;
import '../tasks_panel.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import 'sync_dialog.dart';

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

  List<RemoteEntry> get _selection => [
    for (final e in _entries ?? const <RemoteEntry>[])
      if (_selected.contains(e.path)) e,
  ];

  /// Conexão nova para uma transferência. Sem perguntas: a identidade SSH já foi confirmada ao entrar.
  Future<RemoteFs> _connect() {
    final s = widget.server;
    final known = AppState.instance.knownHosts['${s.host}:${s.port ?? s.kind.defaultPort}'];
    return RemoteFs.connect(s, widget.password, checkHostKey: (fp) => fp == known);
  }

  Future<void> _download(List<RemoteEntry> entries) async {
    final dir = await pickFolder(
      context,
      title: 'Baixar para',
      start: BrowserController.instance.tab.path,
      ok: 'Baixar aqui',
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
              leading: const Icon(Icons.upload_file_rounded),
              title: const Text('Enviar arquivos'),
              onTap: () => Navigator.pop(ctx, 'files'),
            ),
            ListTile(
              leading: const Icon(Icons.drive_folder_upload_rounded),
              title: const Text('Enviar uma pasta'),
              onTap: () => Navigator.pop(ctx, 'folder'),
            ),
            if (clip != null)
              ListTile(
                leading: const Icon(Icons.content_paste_go_rounded),
                title: const Text('Enviar os itens copiados'),
                subtitle: Text(plural(clip.paths.length, 'item', 'itens')),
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
        title: 'Enviar arquivos',
        accept: (_) => true,
        multiple: true,
        start: start,
      );
    } else if (pick == 'folder') {
      final dir = await pickFolder(context, title: 'Enviar uma pasta', start: start, ok: 'Enviar esta');
      paths = dir == null ? null : [dir];
    } else {
      paths = clip!.paths;
    }
    if (paths != null && paths.isNotEmpty) await _upload(paths);
  }

  /// Baixa para uma pasta temporária (nome original, sem " (1)") e abre no app do sistema.
  Future<void> _openRemote(RemoteEntry e) async {
    final tmp = await Directory(joinPath((await getTemporaryDirectory()).path, 'remote_open')).create(recursive: true);
    final dir = (await tmp.createTemp('f')).path;
    final local = joinPath(dir, e.name);
    var ok = false;
    await _busyRun(() async {
      await widget.fs.download(e, dir);
      ok = true;
    }, 'Abrindo ${e.name}');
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
      final send = await confirm(
        context,
        'O arquivo foi alterado. Enviar a nova versão para o servidor?',
        '${baseName(local)} será substituído em $remoteDir.',
        ok: 'Enviar',
      );
      if (!send || !mounted) continue;
      await _busyRun(() => widget.fs.upload(local, remoteDir), 'Nova versão enviada');
      if (remoteDir == _path) _load();
    }
  }

  Future<void> _mkdir() async {
    final name = await promptText(context, 'Nova pasta remota', ok: 'Criar');
    if (name == null || name.isEmpty) return;
    await _busyRun(() => widget.fs.mkdir(remoteJoin(_path, name)), 'Pasta criada');
    _load();
  }

  Future<void> _rename(RemoteEntry e) async {
    final taken = {for (final x in _entries ?? const <RemoteEntry>[]) x.name};
    final name = await promptText(
      context,
      'Renomear',
      initial: e.name,
      ok: 'Renomear',
      validate: (v) => v.trim().isEmpty || v.contains('/') || v.contains(r'\')
          ? 'Nome inválido'
          : v.trim() != e.name && taken.contains(v.trim())
          ? 'Já existe um item com esse nome'
          : null,
    );
    if (name == null || name == e.name) return; // promptText já devolve sem espaços nas pontas
    await _busyRun(() => widget.fs.rename(e, name), 'Renomeado');
    _load();
  }

  Future<void> _delete(List<RemoteEntry> entries) async {
    final what = entries.length == 1 ? entries.single.name : plural(entries.length, 'item', 'itens');
    if (!await confirm(context, 'Excluir no servidor?', what, ok: 'Excluir', destructive: true)) return;
    await _busyRun(() async {
      for (final e in entries) {
        await widget.fs.delete(e);
      }
    }, 'Excluído');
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
                _selected.isEmpty ? widget.server.title : plural(_selected.length, 'selecionado', 'selecionados'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              Text(_path, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
          actions: [
            if (_selected.isNotEmpty) ...[
              IconButton(
                tooltip: 'Selecionar tudo',
                icon: const Icon(Icons.select_all_rounded),
                onPressed: () => setState(() => _selected.addAll([for (final e in entries ?? const []) e.path])),
              ),
              IconButton(
                tooltip: 'Baixar',
                icon: const Icon(Icons.download_rounded),
                onPressed: () => _download(_selection),
              ),
              IconButton(
                tooltip: 'Excluir',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _delete(_selection),
              ),
            ] else if (_path != '/' || widget.server.kind != RemoteKind.smb) ...[
              // na raiz do SMB só há compartilhamentos
              IconButton(tooltip: 'Nova pasta', icon: const Icon(Icons.create_new_folder_rounded), onPressed: _mkdir),
              IconButton(tooltip: 'Enviar', icon: const Icon(Icons.upload_rounded), onPressed: _uploadMenu),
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
        bottomNavigationBar: const TasksPanel(),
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
                    final selected = _selected.contains(e.path);
                    void toggle() => setState(() => selected ? _selected.remove(e.path) : _selected.add(e.path));
                    return ListTile(
                      selected: selected,
                      onLongPress: toggle,
                      leading: FileIcon(path: e.name, isDir: e.isDir, size: 40),
                      title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        [
                          if (!e.isDir) formatBytes(e.size),
                          if (e.modified != null) formatRelativeDate(e.modified!),
                        ].join(' • '),
                      ),
                      onTap: _selected.isNotEmpty
                          ? toggle
                          : e.isDir
                          ? () => _open(e.path)
                          : () => _download([e]),
                      trailing: _selected.isNotEmpty
                          ? Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded)
                          : PopupMenuButton<String>(
                              onSelected: (v) => switch (v) {
                                'open' => _openRemote(e),
                                'dl' => _download([e]),
                                'ren' => _rename(e),
                                _ => _delete([e]),
                              },
                              itemBuilder: (_) => [
                                if (!e.isDir) const PopupMenuItem(value: 'open', child: Text('Abrir em outro app')),
                                const PopupMenuItem(value: 'dl', child: Text('Baixar')),
                                // Na raiz do SMB os itens são compartilhamentos; S3 só renomeia arquivos.
                                if (!(widget.server.kind == RemoteKind.smb && _path == '/') &&
                                    !(widget.server.kind == RemoteKind.s3 && e.isDir))
                                  const PopupMenuItem(value: 'ren', child: Text('Renomear')),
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
