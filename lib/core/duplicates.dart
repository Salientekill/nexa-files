import 'dart:io';

import 'analysis.dart';
import 'content_hash.dart';
import 'file_memo.dart';
import 'jobs.dart';
import 'worker_pool.dart';

typedef _Task = ({String path, int size, bool full, MemoEntry? known});
typedef _Hashed = ({String hash, int modified, bool fresh});

/// Roda nos isolates do [WorkerPool]. null = sumiu, mudou de tamanho ou não deu para ler.
_Hashed? _hash(_Task t) {
  try {
    final st = File(t.path).statSync();
    if (st.type != FileSystemEntityType.file || st.size != t.size) return null;
    final ms = st.modified.millisecondsSinceEpoch;
    if (t.known case (final size, final modified, final String hash) when size == t.size && modified == ms) {
      return (hash: hash, modified: ms, fresh: false);
    }
    return (hash: t.full ? fullHash(t.path, t.size) : edgesHash(t.path, t.size), modified: ms, fresh: true);
  } on FileSystemException {
    return null;
  }
}

/// Grupos de arquivos com conteúdo idêntico, maiores primeiro, entre os [candidates] (ex.: os grupos de mesmo tamanho
/// do índice). Em cada grupo a cópia mais antiga vem primeiro: é a que a limpeza mantém.
/// [memoDir]: onde guardar os hashes, para a próxima vez só ler o que mudou.
///
/// Etapa 1: começo e fim de cada arquivo, que já separam quase todos. Etapa 2: o conteúdo inteiro dos que sobraram.
Job<List<AnalysisItem>> duplicatesJob(
  Iterable<AnalysisItem> candidates, {
  OnStage? onStage,
  String? memoDir,
  int? workers,
}) {
  final pool = WorkerPool<_Task, _Hashed?>(_hash, size: workers);
  return Job.wrap(_find(candidates, pool, onStage, memoDir).whenComplete(pool.close), onCancel: pool.close);
}

Future<List<AnalysisItem>> _find(
  Iterable<AnalysisItem> candidates,
  WorkerPool<_Task, _Hashed?> pool,
  OnStage? onStage,
  String? memoDir,
) async {
  final memo = FileMemo.open(memoDir, 'duplicates');
  final modified = <String, int>{};

  /// Grupos de mesmo tamanho e mesmo hash entre [files] (caminho, tamanho).
  Future<List<List<(String, int)>>> match(List<(String, int)> files, {required bool full}) async {
    final kind = full ? 'tudo' : 'pontas';
    final groups = <(int, String), List<(String, int)>>{};
    final total = full ? files.fold<int>(0, (s, f) => s + f.$2) : files.length;
    var done = 0;
    void progress() => onStage?.call((stage: full ? 2 : 1, stages: 2, done: done, total: total, bytes: full));
    progress();
    await pool.run(
      [for (final (path, size) in files) (path: path, size: size, full: full, known: memo.entry(path, kind: kind))],
      (i, out) {
        final (path, size) = files[i];
        done += full ? size : 1;
        progress();
        if (out == null) return;
        modified[path] = out.modified;
        if (out.fresh) {
          memo.put(path, out.hash, kind: kind, size: size, modified: DateTime.fromMillisecondsSinceEpoch(out.modified));
        }
        (groups[(size, out.hash)] ??= []).add(files[i]);
      },
    );
    return [
      for (final g in groups.values)
        if (g.length > 1) g,
    ];
  }

  try {
    final bySize = <int, List<(String, int)>>{};
    for (final c in candidates) {
      if (c.size > 0 && !c.isDir) (bySize[c.size] ??= []).add((c.path, c.size));
    }
    final alike = await match([
      for (final g in bySize.values)
        if (g.length > 1) ...g,
    ], full: false);
    // Os maiores antes: os núcleos terminam juntos, em vez de um ficar sozinho com um vídeo no fim.
    final big = [
      for (final g in alike)
        if (g.first.$2 > edgesCover) ...g,
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final groups = [...alike.where((g) => g.first.$2 <= edgesCover), ...await match(big, full: true)];
    for (final g in groups) {
      g.sort((a, b) {
        final byDate = modified[a.$1]!.compareTo(modified[b.$1]!);
        return byDate != 0 ? byDate : a.$1.compareTo(b.$1); // desempate estável: a ordem de chegada varia
      });
    }
    groups.sort((a, b) {
      final bySize = b.first.$2.compareTo(a.first.$2);
      return bySize != 0 ? bySize : a.first.$1.compareTo(b.first.$1);
    });
    return [
      for (final (i, g) in groups.indexed)
        for (final (path, size) in g)
          AnalysisItem(
            path: path,
            size: size,
            modified: DateTime.fromMillisecondsSinceEpoch(modified[path]!),
            group: i + 1,
            count: g.length,
          ),
    ];
  } finally {
    memo.save(); // também ao cancelar: a próxima continua daqui
  }
}
