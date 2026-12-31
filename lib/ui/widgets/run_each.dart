import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/jobs.dart';
import '../../core/notifications.dart';
import '../../l10n/l10n.dart';
import 'work_cards.dart';

/// O item da vez em [runEach]: um passo demorado diz por aqui o que já fez e como parar.
class RunningStep {
  RunningStep(this._tell);
  final void Function(String detail) _tell;
  VoidCallback? onCancel;

  void tell(String detail) => _tell(detail);
}

/// Roda [step] em cada item, um por vez, sem travar o app: se demorar, um cartão flutuante e a notificação mostram o
/// andamento, com Cancelar (o que já foi feito fica feito). Continua com a tela que o começou fechada e com o app em
/// segundo plano. [step] devolve false para pular o item (conta em `skipped`); erro de arquivo (em uso, sem permissão)
/// conta em `failed`, sem interromper os outros; `error` guarda a primeira dessas falhas, para dizer a causa.
Future<({List<T> done, int failed, int skipped, FileSystemException? error})> runEach<T>(
  BuildContext context,
  String title,
  List<T> items,
  Future<bool> Function(T item, RunningStep now) step,
) async {
  final done = <T>[], l = context.l10n;
  var failed = 0, skipped = 0, cancelled = false;
  FileSystemException? error;
  TaskNotice? notice;
  String? detail;
  late final RunningStep now;
  final work = Work(title, () {
    cancelled = true;
    now.onCancel?.call();
  });

  var at = 0;
  void show() {
    work.update(
      [if (items.length > 1) l.progressOf('$at', '${items.length}'), ?detail].join(' · '),
      items.length > 1 ? at / items.length : null, // um item só não tem "1 de 1" para contar: a barra fica andando
    );
    notice?.progress(work.text, fraction: work.fraction);
  }

  now = RunningStep((d) {
    detail = d;
    show();
  });
  void open() {
    if (notice != null) return;
    // Sem as reticências: no fim ela diz "Restaurando: concluído".
    notice = TaskNotice(title.replaceAll('…', ''), onCancel: work.cancel);
    show();
    Works.instance.add(work);
  }

  final slow = Timer(const Duration(milliseconds: 400), open);
  // Saiu do app antes disso: só com a notificação o Android deixa continuar.
  final life = AppLifecycleListener(onInactive: open);
  show();
  final shown = Stopwatch()..start();
  try {
    for (final (n, item) in items.indexed) {
      if (cancelled) break;
      try {
        await step(item, now) ? done.add(item) : skipped++;
      } on FileSystemException catch (e) {
        failed++; // em uso, sem permissão, sem espaço…
        error ??= e; // a primeira causa basta para a mensagem final
      } on JobCancelled {
        break;
      }
      at = n + 1;
      if (shown.elapsedMilliseconds < 100) continue;
      shown.reset();
      show();
    }
  } finally {
    slow.cancel();
    life.dispose();
    Works.instance.remove(work);
    // Com o app na tela, o resultado aparece nele; fora dela, quem conta é a notificação.
    final away = WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed;
    notice?.finish(ok: away && !cancelled ? failed == 0 : null, text: failed > 0 ? '${error?.message}' : '');
  }
  return (done: done, failed: failed, skipped: skipped, error: error);
}
