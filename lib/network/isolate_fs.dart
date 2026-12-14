import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../l10n/l10n.dart';
import 'remote_fs.dart';
import 'remote_stream.dart';

typedef _Start = ({
  SendPort port,
  RemoteServer server,
  String password,
  String? hostKey,
  Locale locale,
  RootIsolateToken? token,
});

/// Um servidor atendido em outro isolate. A criptografia do SFTP é Dart puro e pesada: na thread da interface
/// (que no Android é a principal) um arquivo grande travaria a tela.
class IsolateFs implements RemoteFs {
  IsolateFs._(this._port, this._isolate);

  final ReceivePort _port;
  final Isolate _isolate;
  final _ready = Completer<SendPort>();
  final _calls = <int, ({Completer<Object?> done, OnBytes? onBytes})>{};
  final _cancelled = <int, Object>{}; // erro de quem cancelou, entregue quando o outro lado terminar de limpar
  var _next = 0;
  var _closed = false;

  /// [hostKey]: identidade SSH já confirmada pela pessoa; qualquer outra é recusada.
  static Future<RemoteFs> connect(RemoteServer server, String password, {String? hostKey}) async {
    final port = ReceivePort();
    final _Start start = (
      port: port.sendPort,
      server: server,
      password: password,
      hostKey: hostKey,
      locale: appLocale,
      token: RootIsolateToken.instance,
    );
    final Isolate isolate;
    try {
      isolate = await Isolate.spawn(_serve, start, onError: port.sendPort, onExit: port.sendPort);
    } on Object {
      port.close();
      rethrow;
    }
    final fs = IsolateFs._(port, isolate);
    port.listen(fs._onMessage);
    await fs._ready.future;
    return fs;
  }

  void _onMessage(Object? msg) {
    switch (msg) {
      case SendPort commands:
        _ready.complete(commands);
      case (int id, int bytes):
        if (_cancelled.containsKey(id)) return;
        try {
          _calls[id]?.onBytes?.call(bytes);
        } on Object catch (e) {
          // Cancelado aqui: avisa o outro lado, que para no próximo bloco, apaga o parcial e só então responde.
          _cancelled[id] = e;
          _ready.future.then((p) => p.send((id, 'stop', const <Object?>[]))).ignore();
        }
      case (int id, Object? value, String? error):
        final done = _calls.remove(id)?.done;
        final failure = _cancelled.remove(id) ?? (error == null ? null : RemoteFailure(error));
        failure == null ? done?.complete(value) : done?.completeError(failure);
      default:
        // Falha ao conectar (String), erro solto ([erro, pilha]) ou fim do isolate (null).
        _fail(switch (msg) {
          String s => s,
          [final e, ...] => '$e',
          _ => currentL10n.coreJobKilled,
        });
    }
  }

  void _fail(String error) {
    _closed = true;
    _port.close();
    _isolate.kill(priority: Isolate.immediate);
    if (!_ready.isCompleted) _ready.completeError(RemoteFailure(error));
    for (final c in _calls.values) {
      c.done.completeError(RemoteFailure(error));
    }
    _calls.clear();
  }

  Future<T> _call<T>(String op, List<Object?> args, [OnBytes? onBytes]) async {
    if (_closed) throw RemoteFailure(currentL10n.coreJobKilled);
    final commands = await _ready.future;
    final id = _next++;
    final done = Completer<Object?>();
    _calls[id] = (done: done, onBytes: onBytes);
    commands.send((id, op, args));
    return await done.future as T;
  }

  @override
  Future<List<RemoteEntry>> list(String path) => _call('list', [path]);
  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) =>
      _call('download', [entry, localDir, resume], onBytes);
  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) =>
      _call('upload', [localFile, remoteDir, name], onBytes);
  @override
  Future<void> mkdir(String path) => _call('mkdir', [path]);
  @override
  Future<void> delete(RemoteEntry entry) => _call('delete', [entry]);
  @override
  Future<void> rename(RemoteEntry entry, String newName) => _call('rename', [entry, newName]);

  /// Endereço local para abrir [entry] sem baixar; o servidor dele roda no outro isolate e acaba com [close].
  Future<String> stream(RemoteEntry entry) => _call('stream', [entry]);

  @override
  Future<void> close() async {
    if (_closed) return;
    try {
      await _call<void>('close', const []).timeout(const Duration(seconds: 5));
    } on Object {
      // conexão já caída: encerra do mesmo jeito
    }
    if (!_closed) _fail(currentL10n.coreJobKilled);
  }
}

/// Erro vindo do outro isolate: o texto já é o da mensagem original.
class RemoteFailure implements Exception {
  const RemoteFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class _Stopped implements Exception {
  const _Stopped();
}

Future<void> _serve(_Start start) async {
  appLocale = start.locale;
  // A chave privada do SFTP vem do cofre do sistema, por canal nativo.
  if (start.token case final token?) BackgroundIsolateBinaryMessenger.ensureInitialized(token);
  final RemoteFs fs;
  try {
    fs = await RemoteFs.connect(start.server, start.password, checkHostKey: (fp) => fp == start.hostKey);
  } on Object catch (e) {
    start.port.send('$e');
    return;
  }
  final stopped = <int>{};
  final streams = fs is RangeReader ? RemoteStreamServer(fs as RangeReader) : null;
  final commands = ReceivePort();
  commands.listen((msg) async {
    final (id, op, args) = msg as (int, String, List<Object?>);
    if (op == 'stop') {
      stopped.add(id);
      return;
    }
    var pending = 0;
    final clock = Stopwatch()..start();
    void onBytes(int n) {
      if (stopped.remove(id)) throw const _Stopped();
      pending += n;
      if (clock.elapsedMilliseconds < 100) return;
      start.port.send((id, pending));
      pending = 0;
      clock.reset();
    }

    try {
      final Object? value = switch (op) {
        'list' => await fs.list(args[0]! as String),
        'download' => await _void(
          fs.download(args[0]! as RemoteEntry, args[1]! as String, onBytes: onBytes, resume: args[2]! as bool),
        ),
        'upload' => await _void(
          fs.upload(args[0]! as String, args[1]! as String, name: args[2] as String?, onBytes: onBytes),
        ),
        'stream' => await streams!.publish(args[0]! as RemoteEntry),
        'mkdir' => await _void(fs.mkdir(args[0]! as String)),
        'delete' => await _void(fs.delete(args[0]! as RemoteEntry)),
        'rename' => await _void(fs.rename(args[0]! as RemoteEntry, args[1]! as String)),
        _ => await _void(fs.close()),
      };
      if (pending > 0) start.port.send((id, pending));
      start.port.send((id, value, null));
    } on Object catch (e) {
      start.port.send((id, null, e is FileSystemException ? e.message : '$e'));
    }
    stopped.remove(id);
  });
  start.port.send(commands.sendPort);
}

Future<Object?> _void(Future<void> f) async {
  await f;
  return null;
}
