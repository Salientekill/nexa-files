import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../core/fs.dart';
import '../core/platform_bridge.dart';
import '../core/transfer.dart';
import '../l10n/l10n.dart';
import 'remote_fs.dart';

class _Cancelled implements Exception {
  const _Cancelled();
}

/// Um arquivo a transferir. Ao baixar, [remote] vai para a pasta local [dir]; ao enviar, [local] vai para a
/// pasta remota [dir].
class _Item {
  const _Item({this.remote, this.local = '', required this.dir, required this.size});
  final RemoteEntry? remote;
  final String local, dir;
  final int size;
  String get name => remote?.name ?? baseName(local);
}

/// Download ou upload de arquivos e pastas num servidor (SFTP, FTP, SMB, WebDAV, S3, Drive). Abre uma conexão
/// própria: continua com a tela do servidor fechada e não trava a navegação. É um [TransferTask], então usa o
/// mesmo cartão de progresso e a mesma notificação das cópias locais.
class RemoteTransferTask extends TransferTask {
  RemoteTransferTask.download({
    required this.connect,
    required List<RemoteEntry> this.entries,
    required super.targetDir,
    super.policy,
  }) : _pending = null,
       super(sources: [for (final e in entries) e.path], move: false);

  /// [targetDir] é a pasta remota.
  RemoteTransferTask.upload({required this.connect, required super.sources, required super.targetDir, super.policy})
    : entries = null,
      _pending = null,
      super(move: false);

  RemoteTransferTask._retry(RemoteTransferTask t)
    : connect = t.connect,
      entries = t.entries,
      _pending = List.of(t._failed),
      super(sources: t.sources, targetDir: t.targetDir, move: false, policy: t.policy);

  final Future<RemoteFs> Function() connect;
  final List<RemoteEntry>? entries; // null = envio
  final List<_Item>? _pending; // nova tentativa: só estes
  final _failed = <_Item>[];
  final _remoteLists = <String, Map<String, RemoteEntry>>{};
  final _partials = <_Item, (String, bool)>{}; // pasta do parcial e se dá para retomar
  final _cancelled = Completer<void>();
  RemoteFs? _fs;
  Future<void> _op = Future.value(); // transferência em curso, já sem erros

  bool get isUpload => entries == null;
  bool get canRetry => finished && _failed.isNotEmpty;

  /// Nova tarefa só com o que falhou ou não chegou a começar.
  RemoteTransferTask retry() => RemoteTransferTask._retry(this);

  @override
  String get title => isUpload ? currentL10n.networkUploading : currentL10n.networkDownloading;

  @override
  List<String> get touched => isUpload ? const [] : super.touched;

  // A rede tem a própria fila (_maxRunning), e parar no meio derrubaria a conexão.
  @override
  bool get canPause => false;
  @override
  bool get queues => false;

  @override
  void cancel() {
    super.cancel();
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  // No máximo duas por vez: servidores caseiros limitam conexões e a rede é uma só.
  static const _maxRunning = 2;
  static int _running = 0;
  static final _queue = <Completer<void>>[];

  Future<void> _acquire() async {
    if (_running < _maxRunning) {
      _running++;
      return;
    }
    final turn = Completer<void>();
    _queue.add(turn);
    await Future.any([turn.future, _cancelled.future]); // quem sai passa a própria vaga
    if (!turn.isCompleted) {
      _queue.remove(turn);
      throw const _Cancelled();
    }
  }

  static void _release() => _queue.isEmpty ? _running-- : _queue.removeAt(0).complete();

  /// Espera [work], mas desiste na hora se cancelarem: conexão parada não segura o botão.
  Future<T> _orCancel<T>(Future<T> work) {
    work.ignore();
    return Future.any([work, _cancelled.future.then<T>((_) => throw const _Cancelled())]);
  }

  void _onBytes(int n) {
    if (cancelRequested) throw const _Cancelled();
    doneBytes += n;
    tick();
  }

  @override
  Future<void> run() async {
    var acquired = false;
    final staging = joinPath(targetDir, partialDownloadsDir);
    final saved = <String>[];
    try {
      await _acquire();
      acquired = true;
      if (cancelRequested) throw const _Cancelled();
      _fs = await _orCancel(connect());
      final List<_Item> items = _pending ?? await _orCancel(isUpload ? _planUpload() : _planDownload());
      totalBytes = items.fold(0, (sum, i) => sum + i.size);
      startRunning();
      for (final (n, item) in items.indexed) {
        if (cancelRequested) break;
        current = item.name;
        try {
          final path = await _withRetry(() => isUpload ? _upload(item) : _download(item, staging));
          if (path != null) saved.add(path);
          doneFiles++;
        } on _Cancelled {
          break;
        } on _Disconnected catch (e) {
          _failed.addAll(items.skip(n));
          errors.add(currentL10n.networkConnectionLost(e.cause));
          break;
        } on Object catch (e) {
          _failed.add(item);
          errors.add('${item.name}: ${_message(e)}');
        }
      }
      state = cancelRequested
          ? TransferState.cancelled
          : _failed.isEmpty
          ? TransferState.done
          : TransferState.failed;
    } on _Cancelled {
      state = TransferState.cancelled;
    } on Object catch (e) {
      errors.add(_message(e));
      state = TransferState.failed;
    } finally {
      if (acquired) _release();
      // Cancelou: dá tempo de o envio apagar o parcial no servidor (e de o download soltar o arquivo).
      await _op.timeout(const Duration(seconds: 5)).catchError((_) {});
      unawaited(_fs?.close().catchError((_) {}));
      if (!isUpload) await _cleanPartials(staging);
    }
    if (saved.isNotEmpty) await scanMedia(saved);
    tick(force: true);
  }

  /// Pasta do parcial de [item]. Sem a data do arquivo não há como saber se ele ainda é o mesmo: não retoma.
  (String, bool) _partialFor(_Item item, String staging) => _partials[item] ??= () {
    final r = item.remote!;
    final key = '${md5.convert(utf8.encode('${r.path}|${r.size}|${r.modified?.millisecondsSinceEpoch}'))}';
    final resumable = r.modified != null && r.size > 0 && _active.add(joinPath(staging, key));
    return (
      joinPath(staging, resumable ? key : 'x${DateTime.now().microsecondsSinceEpoch}-${_partials.length}'),
      resumable,
    );
  }();

  static final _active = <String>{}; // parciais em uso: o mesmo arquivo baixado duas vezes não divide um

  /// Guarda só o que uma nova tentativa pode continuar, e por uma semana.
  Future<void> _cleanPartials(String staging) async {
    for (final (dir, resumable) in _partials.values) {
      if (!resumable || cancelRequested) await deletePermanently(dir).catchError((_) {});
      if (resumable) _active.remove(dir);
    }
    try {
      await for (final d in Directory(staging).list(followLinks: false)) {
        if (_active.contains(d.path) || d is! Directory) continue;
        final files = await d.list().toList();
        final newest = files.isEmpty ? (await d.stat()).modified : (await files.first.stat()).modified;
        if (DateTime.now().difference(newest).inDays >= partialDownloadDays) await deletePermanently(d.path);
      }
      await Directory(staging).delete(); // só sai se estiver vazia
    } on FileSystemException {
      // não existe, ou ainda guarda parciais
    }
  }

  static String _message(Object e) => e is FileSystemException ? e.message : '$e';

  /// Falhou: se a conexão caiu, reconecta e tenta o mesmo arquivo mais uma vez; se ela está viva, o problema é
  /// do arquivo (sem permissão, disco cheio) e segue para o próximo.
  Future<T> _withRetry<T>(Future<T> Function() start) async {
    Future<T> op() {
      final work = start();
      _op = work.then<void>((_) {}, onError: (_) {});
      return work;
    }

    final before = doneBytes;
    try {
      return await _orCancel(op());
    } on _Cancelled {
      rethrow;
    } on Object catch (first) {
      doneBytes = before;
      try {
        await _orCancel(_fs!.list(isUpload ? targetDir : remoteParent(sources.first)))
            .timeout(const Duration(seconds: 15));
      } on _Cancelled {
        rethrow;
      } on Object {
        unawaited(_fs?.close().catchError((_) {}));
        try {
          _fs = await _orCancel(connect());
        } on _Cancelled {
          rethrow;
        } on Object {
          throw _Disconnected(_message(first));
        }
        return _orCancel(op());
      }
      rethrow;
    }
  }

  // ---- Baixar ----

  Future<List<_Item>> _planDownload() async {
    final items = <_Item>[];
    Future<void> walk(RemoteEntry dir, String local) async {
      await Directory(local).create(recursive: true);
      for (final e in await _fs!.list(dir.path)) {
        if (cancelRequested) throw const _Cancelled();
        // Nome vindo do servidor não pode escapar da pasta local ("..", "C:").
        if (!isSafeRemoteName(e.name)) {
          errors.add(currentL10n.networkNameUnsupported(e.name));
        } else if (e.isDir) {
          await walk(e, joinPath(local, e.name));
        } else {
          items.add(_Item(remote: e, dir: local, size: e.size));
        }
      }
    }

    for (final e in entries!) {
      if (!isSafeRemoteName(e.name)) {
        errors.add(currentL10n.networkNameUnsupported(e.name));
      } else if (!e.isDir) {
        items.add(_Item(remote: e, dir: targetDir, size: e.size));
      } else {
        // "Manter os dois" vale para a pasta inteira; nos outros casos o conteúdo se junta ao que já existe.
        final local = policy == ConflictPolicy.keepBoth
            ? await uniquePath(targetDir, e.name)
            : joinPath(targetDir, e.name);
        await walk(e, local);
      }
    }
    return items;
  }

  /// Baixa numa pasta oculta ao lado e só então põe no lugar: interrompido, nada incompleto aparece, e baixar de
  /// novo continua de onde parou.
  Future<String?> _download(_Item item, String staging) async {
    final remote = item.remote!;
    var target = joinPath(item.dir, remote.name);
    final exists = await FileSystemEntity.type(target, followLinks: false) != FileSystemEntityType.notFound;
    if (exists && policy == ConflictPolicy.skip) {
      doneBytes += item.size;
      skippedBytes += item.size;
      return null;
    }
    final (tmp, resumable) = _partialFor(item, staging);
    await Directory(tmp).create(recursive: true);
    final got = File(joinPath(tmp, remote.name));
    if (resumable && await got.exists()) {
      // A lista pode ser antiga: se o arquivo mudou no servidor, emendar daria um arquivo corrompido.
      final now = (await _fs!.list(remoteParent(remote.path))).where((e) => e.path == remote.path).firstOrNull;
      if (now?.size == remote.size && now?.modified == remote.modified) {
        skippedBytes += await got.length();
      } else {
        await got.delete();
      }
    }
    await _fs!.download(remote, tmp, onBytes: _onBytes, resume: true);
    if (cancelRequested) throw const _Cancelled(); // biblioteca que terminou apesar do cancelar
    final size = await got.length();
    // Sem data (alguns FTP e SMB) não dá para saber se o arquivo cresceu; menor que o anunciado é sempre corte.
    if (resumable ? size != remote.size : size < remote.size) {
      await got.delete();
      throw FileSystemException(currentL10n.networkDownloadIncomplete, remote.path);
    }
    if (remote.modified != null) {
      try {
        await got.setLastModified(remote.modified!);
      } on FileSystemException {
        // Data é cosmética; nem todo armazenamento deixa mudar.
      }
    }
    await Directory(item.dir).create(recursive: true);
    if (exists) {
      policy == ConflictPolicy.overwrite && await FileSystemEntity.isFile(target)
          ? await File(target).delete()
          : target = await uniquePath(item.dir, remote.name);
    }
    await got.rename(target);
    await Directory(tmp).delete().catchError((_) => Directory(tmp));
    return target;
  }

  // ---- Enviar ----

  Future<Map<String, RemoteEntry>> _remoteNames(String dir) async =>
      _remoteLists[dir] ??= {for (final e in await _fs!.list(dir)) e.name: e};

  static String _freeName(String name, bool Function(String) taken) {
    if (!taken(name)) return name;
    final dot = name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name, ext = dot > 0 ? name.substring(dot) : '';
    var i = 1;
    while (taken('$stem ($i)$ext')) {
      i++;
    }
    return '$stem ($i)$ext';
  }

  Future<String> _remoteDir(String parent, String name) async {
    final path = remoteJoin(parent, name);
    final known = await _remoteNames(parent);
    if (!(known[name]?.isDir ?? false)) {
      await _fs!.mkdir(path);
      known[name] = RemoteEntry(path: path, isDir: true);
      _remoteLists[path] = {}; // recém-criada: vazia
    }
    return path;
  }

  Future<List<_Item>> _planUpload() async {
    final items = <_Item>[];
    Future<void> walk(String local, String remote) async {
      for (final e in await Directory(local).list(followLinks: false).toList()) {
        if (cancelRequested) throw const _Cancelled();
        if (e is Directory) {
          await walk(e.path, await _remoteDir(remote, baseName(e.path)));
        } else if (e is File) {
          items.add(_Item(local: e.path, dir: remote, size: await e.length()));
        }
      }
    }

    for (final s in sources) {
      if (await FileSystemEntity.isDirectory(s)) {
        final name = policy == ConflictPolicy.keepBoth
            ? _freeName(baseName(s), (await _remoteNames(targetDir)).containsKey)
            : baseName(s);
        await walk(s, await _remoteDir(targetDir, name));
      } else {
        items.add(_Item(local: s, dir: targetDir, size: await File(s).length()));
      }
    }
    return items;
  }

  Future<String?> _upload(_Item item) async {
    final known = await _remoteNames(item.dir);
    var name = item.name;
    if (known.containsKey(name)) {
      if (policy == ConflictPolicy.skip) {
        doneBytes += item.size;
        return null;
      }
      if (policy == ConflictPolicy.keepBoth || known[name]!.isDir) name = _freeName(name, known.containsKey);
    }
    await _fs!.upload(item.local, item.dir, name: name, onBytes: _onBytes);
    known[name] = RemoteEntry(path: remoteJoin(item.dir, name), isDir: false, size: item.size);
    return null;
  }
}

/// A conexão caiu e não voltou: não adianta tentar os próximos.
class _Disconnected implements Exception {
  const _Disconnected(this.cause);
  final String cause;
}
