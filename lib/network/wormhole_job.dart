import 'dart:async';
import 'dart:isolate';

import 'wormhole.dart';

sealed class WormholeRequest {
  const WormholeRequest();
}

class WormholeSend extends WormholeRequest {
  const WormholeSend(this.path, this.offer);
  final String path;
  final WormholeOffer offer;
}

class WormholeReceive extends WormholeRequest {
  const WormholeReceive(this.code);
  final String code;
}

/// Uma transferência em outro isolate: a criptografia é Dart puro e travaria a tela.
class WormholeJob {
  WormholeJob(WormholeRequest request, {this.onCode, this.onPeer, this.accept, this.onProgress}) {
    _port.listen(_onMessage);
    unawaited(
      Isolate.spawn(_serve, (_port.sendPort, request), onError: _port.sendPort, onExit: _port.sendPort).then<void>(
        (i) => _isolate = i,
        onError: (Object e) => _finish(WormholeException(WormholeError.interrupted, '$e')),
      ),
    );
  }

  final void Function(String code)? onCode;
  final void Function()? onPeer;
  final Future<String?> Function(WormholeOffer offer)? accept;
  final WormholeProgress? onProgress;

  final _port = ReceivePort();
  final _done = Completer<WormholeOffer?>();
  Isolate? _isolate;
  SendPort? _commands;
  bool _cancelled = false;
  Object? _failure;

  /// O que chegou (null ao enviar), ou [WormholeException].
  Future<WormholeOffer?> get result => _done.future;

  /// O outro lado fecha as conexões e apaga o parcial; se não responder, é encerrado.
  void cancel() {
    _cancelled = true;
    _commands?.send(const _Cancel());
    Timer(const Duration(seconds: 6), () => _finish(const WormholeException(WormholeError.interrupted)));
  }

  void _finish(Object? error, [WormholeOffer? offer]) {
    if (_done.isCompleted) return;
    _port.close();
    _isolate?.kill(priority: Isolate.immediate);
    error == null ? _done.complete(offer) : _done.completeError(_failure ?? error);
  }

  Future<void> _onMessage(Object? msg) async {
    switch (msg) {
      case SendPort p:
        _commands = p;
        if (_cancelled) p.send(const _Cancel());
      case ('code', String code):
        onCode?.call(code);
      case 'peer':
        onPeer?.call();
      case (int done, int total):
        onProgress?.call(done, total);
      case ('offer', WormholeOffer offer):
        String? path;
        try {
          path = await accept?.call(offer);
        } on Object catch (e) {
          _failure = e; // ex.: sem espaço ou sem permissão na pasta
        }
        _commands?.send((path,));
      case ('done', WormholeOffer? offer):
        _finish(null, offer);
      case WormholeException e:
        _finish(e);
      default: // erro solto ([erro, pilha]) ou fim do isolate (null)
        _finish(WormholeException(WormholeError.interrupted, msg is List ? '${msg.first}' : ''));
    }
  }
}

class _Cancel {
  const _Cancel();
}

Future<void> _serve((SendPort, WormholeRequest) start) async {
  final (out, request) = start;
  final wormhole = Wormhole();
  final commands = ReceivePort();
  var answer = Completer<String?>();
  commands.listen((m) {
    if (m is (String?,)) {
      if (!answer.isCompleted) answer.complete(m.$1);
    } else {
      wormhole.cancel();
      if (!answer.isCompleted) answer.complete(null);
    }
  });
  out.send(commands.sendPort);
  final clock = Stopwatch()..start();
  void progress(int done, int total) {
    if (done < total && clock.elapsedMilliseconds < 100) return;
    clock.reset();
    out.send((done, total));
  }

  try {
    switch (request) {
      case WormholeSend(:final path, :final offer):
        await wormhole.send(
          path,
          offer,
          onCode: (c) => out.send(('code', c)),
          onPeer: () => out.send('peer'),
          onProgress: progress,
        );
        out.send(('done', null));
      case WormholeReceive(:final code):
        final offer = await wormhole.receive(
          code,
          accept: (o) {
            out.send(('offer', o));
            return answer.future;
          },
          onProgress: progress,
        );
        out.send(('done', offer));
    }
  } on WormholeException catch (e) {
    out.send(e);
  } on Object catch (e) {
    out.send(WormholeException(WormholeError.interrupted, '$e'));
  } finally {
    commands.close();
  }
}
