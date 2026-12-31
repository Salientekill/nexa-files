import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/jobs.dart';
import '../../core/notifications.dart';
import '../../l10n/l10n.dart';

/// O item da vez em [runEach]: um passo demorado diz por aqui o que já fez e como parar.
class RunningStep {
  final _detail = ValueNotifier<String?>(null);
  VoidCallback? onCancel;

  void tell(String detail) => _detail.value = detail;
}

/// Roda [step] em cada item, um por vez. Se demorar, mostra o andamento com Cancelar (o que já foi feito fica feito),
/// na tela e na barra de notificações. [step] devolve false para pular o item (conta em `skipped`); erro de arquivo (em
/// uso, sem permissão) conta em `failed`, sem interromper os outros; `error` guarda a primeira dessas falhas, para dizer
/// a causa.
Future<({List<T> done, int failed, int skipped, FileSystemException? error})> runEach<T>(
  BuildContext context,
  String title,
  List<T> items,
  Future<bool> Function(T item, RunningStep now) step,
) async {
  final done = <T>[], l = context.l10n;
  final at = ValueNotifier(0), now = RunningStep();
  var failed = 0, skipped = 0, cancelled = false;
  FileSystemException? error;
  final nav = Navigator.of(context, rootNavigator: true);
  DialogRoute<void>? dialog;
  TaskNotice? notice;
  // Um item só não tem "1 de 1" para contar: a barra fica andando.
  double? fraction() => items.length > 1 ? at.value / items.length : null;
  String text() =>
      [if (items.length > 1) l.progressOf('${at.value}', '${items.length}'), ?now._detail.value].join(' · ');
  void notify() => notice?.progress(text(), fraction: fraction());
  void cancel() {
    cancelled = true;
    now.onCancel?.call();
  }

  final slow = Timer(const Duration(milliseconds: 400), () {
    notice = TaskNotice(title, onCancel: cancel);
    notify();
    if (!context.mounted) return;
    nav.push(
      dialog = DialogRoute<void>(
        context: context,
        barrierDismissible: false,
        // PopScope: o "voltar" do Android não fecha o diálogo com o trabalho andando.
        builder: (ctx) => PopScope(
          canPop: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([at, now._detail]),
            builder: (_, _) => AlertDialog(
              title: Text(title),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinearProgressIndicator(value: fraction()),
                  if (text().isNotEmpty) ...[const SizedBox(height: 12), Text(text())],
                ],
              ),
              actions: [TextButton(onPressed: cancel, child: Text(ctx.l10n.cancel))],
            ),
          ),
        ),
      ),
    );
  });
  at.addListener(notify);
  now._detail.addListener(notify);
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
      if (shown.elapsedMilliseconds < 100) continue;
      shown.reset();
      at.value = n + 1;
    }
  } finally {
    slow.cancel();
    if (dialog case final d? when d.isActive) nav.removeRoute(d);
    // Com o app na tela, o resultado aparece nele; fora dela, quem conta é a notificação.
    final away = WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed;
    notice?.finish(ok: away && !cancelled ? failed == 0 : null, text: failed > 0 ? '${error?.message}' : '');
    at.dispose();
    now._detail.dispose();
  }
  return (done: done, failed: failed, skipped: skipped, error: error);
}
