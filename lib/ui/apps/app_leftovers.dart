import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/apps.dart';
import '../../core/fs.dart';
import '../widgets/common.dart';

/// Pergunta e apaga as pastas que um app removido deixou ([label] nomeia o app ou os apps).
Future<void> cleanLeftoverDirs(BuildContext context, String label, List<String> dirs) async {
  final ok = await confirm(
    context,
    'Apagar as pastas de $label?',
    'O app foi removido, mas deixou:\n${dirs.map(AppState.instance.friendlyPath).join('\n')}',
    ok: 'Apagar',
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
        ? plural(dirs.length, 'pasta apagada', 'pastas apagadas')
        : '${plural(dirs.length - failed, 'pasta apagada', 'pastas apagadas')}; o Android não deixou apagar $failed',
  );
}

var _asking = false;

/// Apps desinstalados fora do Nexa (avisados pelo PackageRemovedReceiver): oferece limpar os restos.
Future<void> offerRemovedAppCleanup(BuildContext context) async {
  if (_asking || !Platform.isAndroid) return;
  _asking = true;
  try {
    final removed = (await takeRemovedApps()).where((p) => !uninstalledHere.contains(p)).toList();
    final dirs = [for (final p in removed) ...appLeftoverDirs(primaryStorage(), p)];
    if (dirs.isEmpty || !context.mounted) return;
    await cleanLeftoverDirs(context, removed.length == 1 ? removed.first : 'apps removidos', dirs);
  } on PlatformException catch (e) {
    debugPrint('Restos de apps: $e');
  } finally {
    _asking = false;
  }
}
