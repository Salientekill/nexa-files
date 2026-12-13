import '../core/app_state.dart';
import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'folder_sync.dart';
import 'remote_fs.dart';
import 'server_passwords.dart';

// Backup automático (como no ES): envia ao servidor o que ainda não está lá, de tempos em tempos.
// Usa a sincronização "só enviar" (nunca apaga nem sobrescreve) e a senha salva do servidor.

class BackupRule {
  const BackupRule({
    required this.id,
    required this.localDir,
    required this.server,
    required this.remoteDir,
    this.everyHours = 24,
    this.wifiOnly = true,
    this.lastRun,
    this.lastResult,
  });

  final String id;
  final String localDir;
  final RemoteServer server;
  final String remoteDir;
  final int everyHours;
  final bool wifiOnly;
  final DateTime? lastRun;
  final String? lastResult;

  BackupRule withResult(DateTime at, String result) => BackupRule(
    id: id,
    localDir: localDir,
    server: server,
    remoteDir: remoteDir,
    everyHours: everyHours,
    wifiOnly: wifiOnly,
    lastRun: at,
    lastResult: result,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'localDir': localDir,
    'server': server.toJson(),
    'remoteDir': remoteDir,
    'everyHours': everyHours,
    'wifiOnly': wifiOnly,
    'lastRun': lastRun?.toIso8601String(),
    'lastResult': lastResult,
  };

  static BackupRule fromJson(Map<String, dynamic> j) => BackupRule(
    id: j['id'] as String,
    localDir: j['localDir'] as String,
    server: RemoteServer.fromJson((j['server'] as Map).cast<String, dynamic>()),
    remoteDir: j['remoteDir'] as String? ?? '/',
    everyHours: (j['everyHours'] as num?)?.toInt() ?? 24,
    wifiOnly: j['wifiOnly'] as bool? ?? true,
    lastRun: DateTime.tryParse(j['lastRun'] as String? ?? ''),
    lastResult: j['lastResult'] as String?,
  );
}

/// Regras guardadas num JSON próprio: a tarefa de segundo plano lê sem carregar o app inteiro.
class BackupStore {
  BackupStore(this.path);
  final String path;

  Future<List<BackupRule>> load() async {
    final j = await readJsonOrNull(path);
    if (j is! List) return [];
    try {
      return [for (final r in j) BackupRule.fromJson((r as Map).cast<String, dynamic>())];
    } on Object {
      return [];
    }
  }

  Future<void> save(List<BackupRule> rules) => writeJsonAtomic(path, [for (final r in rules) r.toJson()]);

  Future<void> update(BackupRule rule) async {
    final all = await load();
    await save([for (final r in all) r.id == rule.id ? rule : r]);
  }
}

/// Lê do settings.json as impressões digitais SSH já aceitas (a tarefa de fundo não pode perguntar).
Future<Map<String, String>> readKnownHosts(String settingsPath) async {
  final j = await readJsonOrNull(settingsPath);
  return j is Map && j['knownHosts'] is Map ? Map<String, String>.from(j['knownHosts'] as Map) : const {};
}

/// Executa uma regra. Devolve o resumo ("12 enviados", "Nada novo"…); lança em falha de conexão.
Future<String> runBackup(
  BackupRule rule, {
  required String password,
  required Map<String, String> knownHosts,
  void Function(int done, int total, String current)? onProgress,
}) async {
  final s = rule.server;
  final hostKey = '${s.host}:${s.port ?? s.kind.defaultPort}';
  // Em segundo plano não dá para perguntar: só servidores SSH já confirmados antes.
  final fs = await RemoteFs.connect(s, password, checkHostKey: (fp) => knownHosts[hostKey] == fp);
  try {
    return await backupInto(fs, rule, onProgress: onProgress);
  } finally {
    await fs.close();
  }
}

/// O backup em si, com o servidor já conectado (separado para testar sem rede).
Future<String> backupInto(
  RemoteFs fs,
  BackupRule rule, {
  void Function(int done, int total, String current)? onProgress,
}) async {
  await _ensureRemoteDir(fs, rule.remoteDir);
  final local = await listLocalTree(rule.localDir);
  final (remote, dirs) = await listRemoteTree(fs, rule.remoteDir);
  final plan = planSync(local, remote, SyncMode.upload);
  // Nunca sobrescreve: um arquivo editado depois do primeiro envio fica com a versão antiga no servidor.
  final changed = plan.conflicts.isEmpty ? '' : ' (${currentL10n.networkBackupDifferent(plan.conflicts.length)})';
  if (plan.isEmpty) return '${currentL10n.networkBackupNothingNew}$changed';
  final failed = await runSync(fs, rule.localDir, rule.remoteDir, plan, dirs, onProgress ?? (_, _, _) {});
  final sent = plan.upload.length - failed.length;
  final msg = currentL10n.networkBackupSent(sent);
  return '${failed.isEmpty ? msg : currentL10n.networkBackupWithFailures(msg, failed.length)}$changed';
}

/// Cria a pasta de destino (e as acima dela) se ainda não existir.
Future<void> _ensureRemoteDir(RemoteFs fs, String dir) async {
  final parts = dir.split('/').where((p) => p.isNotEmpty).toList();
  var at = '/';
  for (final p in parts) {
    final next = remoteJoin(at, p);
    try {
      final here = await fs.list(at);
      if (!here.any((e) => e.isDir && e.name == p)) await fs.mkdir(next);
    } on Object {
      await fs.mkdir(next); // listagem negada na raiz (ex.: SMB): tenta criar direto
    }
    at = next;
  }
}

/// Tarefa de segundo plano: roda a regra [ruleId] e grava o resultado.
Future<void> runBackupTask({required String storePath, required String settingsPath, required String ruleId}) async {
  final store = BackupStore(storePath);
  final rule = (await store.load()).where((r) => r.id == ruleId).firstOrNull;
  if (rule == null) return;
  String result;
  try {
    await ServerPasswords.migrate([rule.server]);
    final password = await ServerPasswords.read(rule.server);
    if (password == null) {
      result = currentL10n.networkBackupFailedNoPassword;
    } else {
      result = await runBackup(rule, password: password, knownHosts: await readKnownHosts(settingsPath));
    }
  } on Object catch (e) {
    result = currentL10n.networkBackupFailed('$e');
  }
  await store.update(rule.withResult(DateTime.now(), result));
}

String backupStorePath(String supportDir) => joinPath(supportDir, 'backup_rules.json');
