import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'jobs.dart';
import '../l10n/l10n.dart';

/// Vários isolates fazendo o mesmo trabalho, um item por vez cada um. [close] encerra todos na hora, mesmo no meio
/// de um arquivo grande.
class WorkerPool<I, O> {
  /// [work] precisa ser de nível superior (vai para os isolates).
  WorkerPool(this._work, {int? size}) : _size = size ?? max(1, min(Platform.numberOfProcessors - 1, 4));

  final O Function(I item) _work;
  final int _size;
  final _inbox = ReceivePort();
  final _isolates = <Isolate>[];
  final _idle = <SendPort>[];
  var _closed = false, _started = false;

  List<I> _items = const [];
  void Function(int index, O out)? _onResult;
  Completer<void>? _done;
  var _next = 0, _finished = 0;

  /// Processa [items] (os primeiros antes) e chama [onResult] conforme ficam prontos, fora de ordem.
  Future<void> run(List<I> items, void Function(int index, O out) onResult) async {
    if (_closed) throw const JobCancelled();
    if (items.isEmpty) return;
    final done = _done = Completer<void>();
    _items = items;
    _onResult = onResult;
    _next = _finished = 0;
    if (_started) {
      _pump();
    } else {
      _started = true;
      _inbox.listen(_receive);
      for (var i = 0; i < _size; i++) {
        unawaited(
          Isolate.spawn(
            _worker<I, O>,
            (_inbox.sendPort, _work),
            onError: _inbox.sendPort,
            onExit: _inbox.sendPort,
          ).then((iso) {
            _closed ? iso.kill(priority: Isolate.immediate) : _isolates.add(iso);
          }, onError: _fail),
        );
      }
    }
    return done.future;
  }

  void _receive(Object? msg) {
    switch (msg) {
      case SendPort port:
        _idle.add(port);
        _pump();
      case (SendPort port, int index, O out):
        _idle.add(port);
        _finished++;
        try {
          _onResult!(index, out);
        } catch (e, st) {
          return _fail(e, st);
        }
        if (_finished == _items.length) {
          if (!_done!.isCompleted) _done!.complete();
        } else {
          _pump();
        }
      case [final Object? error, _]: // erro não tratado
        _fail('$error');
      case null: // um isolate morreu sem avisar (ex.: sem memória)
        _fail(StateError(currentL10n.coreJobKilled));
    }
  }

  void _pump() {
    while (_idle.isNotEmpty && _next < _items.length) {
      _idle.removeLast().send((_next, _items[_next]));
      _next++;
    }
  }

  void _fail(Object error, [StackTrace? st]) {
    final done = _done;
    if (done != null && !done.isCompleted) done.completeError(error, st);
    close();
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _inbox.close();
    for (final i in _isolates) {
      i.kill(priority: Isolate.immediate);
    }
    final done = _done;
    if (done != null && !done.isCompleted) done.completeError(const JobCancelled());
  }
}

void _worker<I, O>((SendPort, O Function(I)) init) {
  final (out, work) = init;
  final inbox = ReceivePort();
  out.send(inbox.sendPort);
  inbox.listen((msg) {
    final (int index, I item) = msg as (int, I);
    out.send((inbox.sendPort, index, work(item)));
  });
}
