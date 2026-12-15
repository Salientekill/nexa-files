import 'dart:io';

import 'analysis.dart';
import 'fs.dart';
import 'platform_bridge.dart';
import 'trash.dart';

// Limpeza automática: só o que é seguro apagar sem revisão (os grupos pré-marcados do Limpador:
// miniaturas e cache) e itens da lixeira mais antigos que [trashDays]. Roda em segundo plano
// (WorkManager no Android) ou ao abrir o app (Windows), então não pode depender da interface.

class AutoCleanResult {
  const AutoCleanResult(this.at, this.freed, this.files);
  final DateTime at;
  final int freed;
  final int files;

  Map<String, Object> toJson() => {'at': at.toIso8601String(), 'freed': freed, 'files': files};

  static AutoCleanResult? fromJson(Object? j) {
    if (j is! Map) return null;
    final at = DateTime.tryParse(j['at'] as String? ?? '');
    return at == null
        ? null
        : AutoCleanResult(at, (j['freed'] as num?)?.toInt() ?? 0, (j['files'] as num?)?.toInt() ?? 0);
  }
}

Future<AutoCleanResult> runAutoClean({
  required List<String> roots,
  required List<String> cacheDirs,
  required String home,
  int trashDays = 30,
  DateTime? now,
}) async {
  final at = now ?? DateTime.now();
  var (freed, files) = await cleanJunk(roots, cacheDirs, now: at);
  final trash = Trash([for (final r in roots) StorageVolume(path: r, label: '', total: 0, free: 0)], home: home);
  final limit = at.subtract(Duration(days: trashDays));
  for (final item in await trash.list()) {
    if (!item.deletedAt.isBefore(limit)) continue;
    try {
      await trash.deleteForever(item);
      freed += item.size;
      files++;
    } on FileSystemException {
      // Em uso ou sem permissão: fica para a próxima.
    }
  }
  return AutoCleanResult(at, freed, files);
}

/// Apaga só miniaturas e cache ([JunkKind.disposable]). Retorna (bytes liberados, itens).
Future<(int, int)> cleanJunk(
  List<String> roots,
  List<String> cacheDirs, {
  Duration minCacheAge = cacheMinAge,
  DateTime? now,
}) async {
  var freed = 0, files = 0;
  for (final (i, root) in roots.indexed) {
    if (!Directory(root).existsSync()) continue;
    // Cache do app só uma vez (no primeiro volume), senão seria contado em cada um.
    final groups = findJunk(root, i == 0 ? cacheDirs : const [], (_) {}, minCacheAge: minCacheAge, now: now);
    for (final item in groups.where((g) => g.kind.disposable).expand((g) => g.items)) {
      try {
        await File(item.path).delete();
        freed += item.size;
        files++;
      } on FileSystemException {
        // Em uso ou sem permissão: fica para a próxima.
      }
    }
  }
  return (freed, files);
}

Future<AutoCleanResult?> readAutoCleanLog(String path) async => AutoCleanResult.fromJson(await readJsonOrNull(path));

Future<void> writeAutoCleanLog(String path, AutoCleanResult r) => writeJsonAtomic(path, r.toJson());

/// Junta [dir] e o nome do log; mantém o caminho igual entre a UI e a tarefa de segundo plano.
String autoCleanLogPath(String supportDir) => joinPath(supportDir, 'auto_clean.json');
