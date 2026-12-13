import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/apps.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';

/// Pergunta e apaga as pastas que um app removido deixou ([label] nomeia o app ou os apps).
Future<void> cleanLeftoverDirs(BuildContext context, String label, List<String> dirs) async {
  final ok = await confirm(
    context,
    context.l10n.appsLeftoverTitle(label),
    context.l10n.appsLeftoverBody(dirs.map(AppState.instance.friendlyPath).join('\n')),
    ok: context.l10n.appsErase,
    destructive: true,
  );
  if (!ok) return;
  var failed = 0;
  for (final d in dirs) {
    try {
      await deletePermanently(d);
    } on FileSystemException {
      failed++; // Android 11+ pode bloquear Android/data e obb
    }
  }
  if (!context.mounted) return;
  showSnack(
    context,
    failed == 0
        ? context.l10n.appsFoldersDeleted(dirs.length)
        : context.l10n.appsFoldersDeletedPartial(dirs.length - failed, failed),
  );
}

var _asking = false;

/// Apps desinstalados fora do Nexa (avisados pelo PackageRemovedReceiver): oferece limpar os restos.
Future<void> offerRemovedAppCleanup(BuildContext context) async {
  if (_asking || !Platform.isAndroid) return;
  _asking = true;
  try {
    final removed = (await takeRemovedApps()).where((p) => !uninstalledHere.contains(p)).toList();
    if (!AppState.instance.settings.offerCleanAppFolders) return; // a lista já foi esvaziada acima
    final dirs = [for (final p in removed) ...appLeftoverDirs(primaryStorage(), p)];
    if (dirs.isEmpty || !context.mounted) return;
    await cleanLeftoverDirs(context, removed.length == 1 ? removed.first : context.l10n.appsRemovedApps, dirs);
  } on PlatformException catch (e) {
    debugPrint('Restos de apps: $e');
  } finally {
    _asking = false;
  }
}
