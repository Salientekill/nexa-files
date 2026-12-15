import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';

/// Roda [step] em cada item, um por vez. Se demorar, mostra o andamento com Cancelar (o que já foi feito fica feito).
/// [step] devolve false para pular o item (conta em `skipped`); erro de arquivo (em uso, sem permissão) conta em
/// `failed`, sem interromper os outros.
Future<({List<T> done, int failed, int skipped})> runEach<T>(
  BuildContext context,
  String title,
  List<T> items,
  Future<bool> Function(T item) step,
) async {
  final done = <T>[];
  final at = ValueNotifier(0);
  var failed = 0, skipped = 0, cancelled = false;
  final nav = Navigator.of(context, rootNavigator: true);
  DialogRoute<void>? dialog;
  final slow = Timer(const Duration(milliseconds: 400), () {
    if (!context.mounted) return;
    nav.push(
      dialog = DialogRoute<void>(
        context: context,
        barrierDismissible: false,
        // PopScope: o "voltar" do Android não fecha o diálogo com o trabalho andando.
        builder: (ctx) => PopScope(
          canPop: false,
          child: ValueListenableBuilder(
            valueListenable: at,
            builder: (_, n, _) => AlertDialog(
              title: Text(title),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinearProgressIndicator(value: n / items.length),
                  const SizedBox(height: 12),
                  Text(ctx.l10n.progressOf('$n', '${items.length}')),
                ],
              ),
              actions: [TextButton(onPressed: () => cancelled = true, child: Text(ctx.l10n.cancel))],
            ),
          ),
        ),
      ),
    );
  });
  final shown = Stopwatch()..start();
  try {
    for (final (n, item) in items.indexed) {
      if (cancelled) break;
      try {
        await step(item) ? done.add(item) : skipped++;
      } on FileSystemException {
        failed++; // em uso ou sem permissão
      }
      if (shown.elapsedMilliseconds < 100) continue;
      shown.reset();
      at.value = n + 1;
    }
  } finally {
    slow.cancel();
    if (dialog case final d? when d.isActive) nav.removeRoute(d);
  }
  return (done: done, failed: failed, skipped: skipped);
}
