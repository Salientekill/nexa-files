import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/insights_service.dart';
import '../core/notifications.dart';
import '../core/storage_index_service.dart';
import '../core/trash.dart';
import '../l10n/l10n.dart';
import 'browser/browser_controller.dart';
import 'viewers/now_playing.dart' show appNavigator;
import 'widgets/common.dart';
import 'widgets/error_text.dart';
import 'widgets/run_each.dart';

/// Itens da lixeira que estão voltando ou saindo agora: a tela da lixeira não os oferece de novo.
final trashBusy = ValueNotifier<Set<String>>(const {});

Future<T> _reserve<T>(List<TrashItem> items, Future<T> Function() work) async {
  final ids = {for (final i in items) i.id};
  trashBusy.value = {...trashBusy.value, ...ids};
  try {
    return await work();
  } finally {
    trashBusy.value = trashBusy.value.difference(ids);
  }
}

/// Esvazia: tira [items] da lixeira de vez e conta o que aconteceu.
Future<void> emptyFlow(BuildContext context, List<TrashItem> items) async {
  final l = context.l10n, trash = AppState.instance.trash;
  final r = await _reserve(
    items,
    () => runEach(context, l.trashEmptying, items, (i, _) async {
      await trash.deleteForever(i);
      return true;
    }),
  );
  InsightsService.instance.trashChanged().ignore();
  final shown = context.mounted ? context : appNavigator.currentContext;
  if (shown == null || !shown.mounted) return;
  showSnack(
    shown,
    r.failed > 0
        ? l.browserFailedWithReason(r.failed, describeError(r.error!, l))
        : r.done.length < items.length
        ? l.trashEmptyStopped
        : l.uiTrashEmptied,
  );
}

/// Devolve [items] da lixeira para o lugar, com andamento, e conta o que aconteceu. Devolve quantos voltaram.
/// [quiet]: não avisa quando tudo voltou como era ("Desfazer" já mostra isso na lista).
Future<int> restoreFlow(BuildContext from, List<TrashItem> items, {bool quiet = false}) async {
  // O "Desfazer" pode ser tocado depois de a tela que apagou ter fechado.
  final context = from.mounted ? from : appNavigator.currentContext;
  if (context == null || !context.mounted) return 0;
  final app = AppState.instance, l = context.l10n;
  final back = <String>[];
  var renamed = 0, merged = 0;
  final r = await _reserve(
    items,
    () => runEach(context, l.trashRestoring, items, (it, now) async {
      final merge = await app.trash.merges(it);
      final target = await app.trash.restore(
        it,
        onProgress: (n) => now.tell(l.trashItemsBack(n, formatCount(n))),
        onJob: (job) => now.onCancel = job.cancel,
      );
      now.onCancel = null;
      back.add(target);
      if (merge) merged++;
      // O lugar original foi ocupado nesse meio-tempo: o item volta com outro nome, ao lado.
      if (target != it.originalPath) {
        renamed++;
        app.pathsMoved({it.originalPath: target});
      }
      return true;
    }),
  );
  // Mesmo o que falhou ou foi parado pode ter voltado em parte.
  StorageIndexService.instance.markDirty({...back, for (final i in items) i.originalPath});
  BrowserController.instance.refresh();
  InsightsService.instance.trashChanged().ignore();
  final shown = context.mounted ? context : appNavigator.currentContext;
  if (shown == null || !shown.mounted) return back.length;
  final text = r.failed > 0
      ? l.browserUndoFailedWhy(r.failed, describeError(r.error!, l))
      : back.length < items.length
      ? l.trashRestoreStopped
      : merged > 0
      ? l.trashMerged
      : renamed > 0
      ? l.browserUndoRenamed(renamed)
      : quiet
      ? null
      : l.uiTrashRestored;
  if (text != null) showSnack(shown, text);
  return back.length;
}

/// Esvaziar é na hora, mas o disco é limpo depois: com milhares de arquivos, a notificação mostra que ainda anda e
/// segura o app vivo até acabar.
void showPurge(Future<void> work) {
  TaskNotice? notice;
  final slow = Timer(const Duration(seconds: 1), () {
    notice = TaskNotice(currentL10n.trashFreeing)..progress(currentL10n.trashFreeingHint);
  });
  work.whenComplete(() {
    slow.cancel();
    notice?.finish(ok: null);
  }).ignore();
}
