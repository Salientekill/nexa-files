import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

import 'app_state.dart';
import 'auto_clean.dart';
import 'jobs.dart';

const _uniqueName = 'nexa-auto-clean';

/// Ponto de entrada do isolate de segundo plano do WorkManager (Android).
@pragma('vm:entry-point')
void autoCleanDispatcher() {
  Workmanager().executeTask((task, input) async {
    final i = input ?? const <String, dynamic>{};
    final r = await runAutoClean(
      roots: (i['roots'] as String? ?? '').split('\n').where((s) => s.isNotEmpty).toList(),
      cacheDirs: [if (i['cache'] is String) i['cache'] as String],
      home: i['home'] as String? ?? '',
    );
    await writeAutoCleanLog(i['log'] as String, r);
    return true;
  });
}

Future<void> initAutoClean() async {
  if (Platform.isAndroid) await Workmanager().initialize(autoCleanDispatcher);
}

Future<String> autoCleanLog() async => autoCleanLogPath((await getApplicationSupportDirectory()).path);

/// Agenda (ou cancela, com 0) a limpeza a cada [days] dias. No Windows não há agendador de segundo
/// plano: a limpeza roda ao abrir o app, se a última foi há mais de [days] dias.
Future<void> applyAutoClean(int days) async {
  final state = AppState.instance;
  final log = await autoCleanLog();
  final roots = [for (final v in state.volumes) v.path];
  final cache = (await getTemporaryDirectory()).path;
  if (Platform.isAndroid) {
    if (days <= 0) return Workmanager().cancelByUniqueName(_uniqueName);
    await Workmanager().registerPeriodicTask(
      _uniqueName,
      'autoClean',
      frequency: Duration(days: days),
      initialDelay: const Duration(hours: 1),
      inputData: {'roots': roots.join('\n'), 'cache': cache, 'home': state.home, 'log': log},
      constraints: Constraints(requiresBatteryNotLow: true, requiresDeviceIdle: false),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
    return;
  }
  if (days <= 0) return;
  final last = await readAutoCleanLog(log);
  if (last != null && DateTime.now().difference(last.at) < Duration(days: days)) return;
  final home = state.home;
  try {
    final r = await Job.start((_) => runAutoClean(roots: roots, cacheDirs: [cache], home: home)).result;
    await writeAutoCleanLog(log, r);
  } on Object catch (e) {
    debugPrint('Limpeza automática falhou: $e');
  }
}
