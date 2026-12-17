import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

import 'platform_bridge.dart';
import 'app_state.dart';
import 'auto_clean.dart';
import 'fs.dart';
import 'jobs.dart';
import '../l10n/l10n.dart';
import '../network/auto_backup.dart';

const _uniqueName = 'nexa-auto-clean';
const _backupTask = 'backup';

/// Ponto de entrada do isolate de segundo plano do WorkManager (Android).
@pragma('vm:entry-point')
void autoCleanDispatcher() {
  Workmanager().executeTask((task, input) async {
    final i = input ?? const <String, dynamic>{};
    if (task == _backupTask) {
      await _loadLocale(i['settings'] as String);
      await runBackupTask(
        storePath: i['store'] as String,
        settingsPath: i['settings'] as String,
        ruleId: i['rule'] as String,
      );
      return true;
    }
    final r = await runAutoClean(
      roots: (i['roots'] as String? ?? '').split('\n').where((s) => s.isNotEmpty).toList(),
      cacheDirs: [if (i['cache'] is String) i['cache'] as String],
      home: i['home'] as String? ?? '',
      trashDays: (i['trashDays'] as num?)?.toInt() ?? 30,
    );
    await writeAutoCleanLog(i['log'] as String, r);
    return true;
  });
}

/// O isolate de segundo plano não passa pelo [AppState.load]: lê só o idioma do arquivo de configurações.
Future<void> _loadLocale(String settingsPath) async {
  var language = '';
  try {
    final j = jsonDecode(await File(settingsPath).readAsString()) as Map<String, dynamic>;
    language = (j['settings'] as Map?)?['language'] as String? ?? '';
  } on Object catch (e) {
    debugPrint('Idioma ilegível, usando o do sistema: $e');
  }
  appLocale = resolveAppLocale(language);
}

Future<void>? _init;

/// Uma vez por processo; [applyAutoClean], [scheduleBackup] e [cancelBackup] esperam por ela, já que a abertura
/// do app não espera mais.
Future<void> initAutoClean() =>
    _init ??= Platform.isAndroid ? Workmanager().initialize(autoCleanDispatcher) : Future.value();

Future<String> autoCleanLog() async => autoCleanLogPath((await getApplicationSupportDirectory()).path);

/// Agenda (ou cancela, com 0) a limpeza a cada [days] dias. No Windows não há agendador de segundo
/// plano: a limpeza roda ao abrir o app, se a última foi há mais de [days] dias.
Future<void> applyAutoClean(int days) async {
  final state = AppState.instance;
  final log = await autoCleanLog();
  final roots = [for (final v in state.volumes) v.path];
  final cache = (await appTempDir()).path;
  if (Platform.isAndroid) {
    await initAutoClean();
    if (days <= 0) return Workmanager().cancelByUniqueName(_uniqueName);
    await Workmanager().registerPeriodicTask(
      _uniqueName,
      'autoClean',
      frequency: Duration(days: days),
      initialDelay: const Duration(hours: 1),
      inputData: {
        'roots': roots.join('\n'),
        'cache': cache,
        'home': state.home,
        'log': log,
        'trashDays': state.settings.trashDays,
      },
      constraints: Constraints(requiresBatteryNotLow: true, requiresDeviceIdle: false),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
    return;
  }
  if (days <= 0) return;
  final last = await readAutoCleanLog(log);
  if (last != null && DateTime.now().difference(last.at) < Duration(days: days)) return;
  final home = state.home;
  final trashDays = state.settings.trashDays;
  try {
    final r = await Job.start((_) => runAutoClean(roots: roots, cacheDirs: [cache], home: home, trashDays: trashDays))
        .result;
    await writeAutoCleanLog(log, r);
  } on Object catch (e) {
    debugPrint('Limpeza automática falhou: $e');
  }
}

/// "Limpar cache agora": miniaturas e cache do app, fora da tela. Retorna os bytes liberados.
Future<int> clearCacheNow() async {
  final roots = [for (final v in AppState.instance.volumes) v.path];
  final cache = (await appTempDir()).path;
  final (freed, _) = await Job.start((_) => cleanJunk(roots, [cache], minCacheAge: Duration.zero)).result;
  return freed;
}

// ---- Backup automático ----

Future<String> _supportDir() async => (await getApplicationSupportDirectory()).path;

Future<BackupStore> backupStore() async => BackupStore(backupStorePath(await _supportDir()));

/// Agenda a regra no WorkManager (Android). No Windows, [runOverdueBackups] roda ao abrir o app.
Future<void> scheduleBackup(BackupRule rule) async {
  if (!Platform.isAndroid) return;
  await initAutoClean();
  final dir = await _supportDir();
  await Workmanager().registerPeriodicTask(
    'nexa-backup-${rule.id}',
    _backupTask,
    frequency: Duration(hours: rule.everyHours),
    initialDelay: const Duration(minutes: 15),
    inputData: {'store': backupStorePath(dir), 'settings': joinPath(dir, 'settings.json'), 'rule': rule.id},
    constraints: Constraints(
      networkType: rule.wifiOnly ? NetworkType.unmetered : NetworkType.connected,
      requiresBatteryNotLow: true,
    ),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
}

Future<void> cancelBackup(String id) async {
  if (!Platform.isAndroid) return;
  await initAutoClean();
  await Workmanager().cancelByUniqueName('nexa-backup-$id');
}

Future<void> runOverdueBackups() async {
  if (Platform.isAndroid) return;
  final dir = await _supportDir();
  final store = BackupStore(backupStorePath(dir));
  for (final r in await store.load()) {
    final due = r.lastRun == null || DateTime.now().difference(r.lastRun!) >= Duration(hours: r.everyHours);
    if (due) await runBackupTask(storePath: store.path, settingsPath: joinPath(dir, 'settings.json'), ruleId: r.id);
  }
}
