import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show Locale;

import '../l10n/l10n.dart';

typedef Report = void Function(int scanned);

/// Andamento de uma análise em etapas: [done] de [total] na etapa [stage] (a partir de 1) de [stages].
/// [bytes]: done e total são bytes, não arquivos.
typedef StageProgress = ({int stage, int stages, int done, int total, bool bytes});
typedef OnStage = void Function(StageProgress p);

class JobCancelled implements Exception {
  const JobCancelled();
}

/// Trabalho pesado num isolate separado: não trava a interface e pode ser cancelado de verdade
/// (o isolate é encerrado). [onProgress] recebe quantos arquivos já foram vistos.
class Job<T> {
  Job._(this.result, this._cancel);

  final Future<T> result;
  final void Function() _cancel;

  void cancel() => _cancel();

  /// Trabalho que já roda em outro lugar (ex.: o índice compartilhado). Cancelar conclui com
  /// [JobCancelled] e chama [onCancel].
  static Job<T> wrap<T>(Future<T> work, {void Function()? onCancel}) {
    final completer = Completer<T>();
    work.then(
      (v) => completer.isCompleted ? null : completer.complete(v),
      onError: (Object e, StackTrace st) => completer.isCompleted ? null : completer.completeError(e, st),
    );
    return Job._(completer.future, () {
      onCancel?.call();
      if (!completer.isCompleted) completer.completeError(const JobCancelled());
    });
  }

  static Job<T> start<T>(FutureOr<T> Function(Report report) work, {void Function(int)? onProgress}) {
    final completer = Completer<T>();
    final port = ReceivePort();
    Isolate? isolate;
    var cancelled = false;

    void finish() {
      port.close();
      isolate?.kill(priority: Isolate.immediate);
    }

    port.listen((msg) {
      if (msg is int) {
        onProgress?.call(msg);
      } else if (msg is _Done) {
        finish();
        if (!completer.isCompleted) completer.complete(msg.value as T);
      } else if (msg is _Failed) {
        finish();
        if (!completer.isCompleted) completer.completeError(msg.error, StackTrace.fromString(msg.stack));
      } else {
        // onError ([erro, pilha]) ou onExit (null): o isolate morreu sem entregar resultado.
        finish();
        if (!completer.isCompleted) {
          completer.completeError(msg is List ? '${msg.first}' : currentL10n.coreJobKilled);
        }
      }
    });

    // Entrada de nível superior: uma closure local levaria junto a ReceivePort (não enviável).
    Isolate.spawn(_entry<T>, (port.sendPort, work, appLocale), onError: port.sendPort, onExit: port.sendPort).then(
      (iso) {
        isolate = iso;
        if (cancelled) iso.kill(priority: Isolate.immediate);
      },
      onError: (Object e) {
        port.close();
        if (!completer.isCompleted) completer.completeError(e);
      },
    );

    return Job._(completer.future, () {
      cancelled = true;
      finish();
      if (!completer.isCompleted) completer.completeError(const JobCancelled());
    });
  }
}

Future<void> _entry<T>((SendPort, FutureOr<T> Function(Report), Locale) msg) async {
  final (port, work, locale) = msg;
  appLocale = locale; // as globais recomeçam no isolate: sem isto, os erros sairiam sempre em português
  var last = DateTime.now();
  void report(int n) {
    final now = DateTime.now();
    if (now.difference(last).inMilliseconds >= 150) {
      last = now;
      port.send(n);
    }
  }

  try {
    final value = await work(report);
    // exit entrega o resultado sem copiar (o isolate termina aqui de qualquer jeito).
    Isolate.exit(port, _Done(value));
  } catch (e, st) {
    port.send(_Failed('$e', '$st'));
  }
}

class _Done {
  const _Done(this.value);
  final Object? value;
}

class _Failed {
  const _Failed(this.error, this.stack);
  final String error;
  final String stack;
}
