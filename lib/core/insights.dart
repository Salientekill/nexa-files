import 'dart:io';

import 'analysis.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'index_isolate.dart';
import 'jobs.dart';
import 'overview.dart';
import 'storage_index.dart';

// Recomendações da Análise ("Você pode liberar X"): tudo sai do índice, sem tocar no disco, exceto a
// limpeza (pastas de cache fora do índice). Roda num isolate: são várias passadas por todos os arquivos.

const largeFileBytes = 100 * 1024 * 1024;
const largeVideoBytes = 50 * 1024 * 1024;
const oldDownloadDays = 90;
const oldFileDays = 365;
const oldFileBytes = 10 * 1024 * 1024;

/// Duplicados antes do hash: só arquivos a partir deste tamanho entram na estimativa (os pequenos
/// coincidem de tamanho por acaso o tempo todo).
const dupeEstimateMinBytes = 1024 * 1024;

enum RecKind { junk, duplicates, large, videos, oldDownloads, installedApks, screenshots, messengers, oldFiles, trash }

/// Uma subpasta de uma recomendação (ex.: "WhatsApp Images"), com quanto dela foi enviado.
class FolderShare {
  const FolderShare(this.label, this.path, this.size, this.count, {this.sent = 0});
  final String label;
  final String path;
  final int size;
  final int count;
  final int sent; // bytes na subpasta "Sent" (enviados por você)
}

class Recommendation {
  /// Lista completa na interface (lixeira, APKs instalados, duplicados conferidos; testes).
  Recommendation(this.kind, this.items, {this.breakdown = const [], this.estimate})
    : size = estimate?.$1 ?? items.fold(0, (s, i) => s + i.size),
      count = estimate?.$2 ?? items.length,
      preview = items.take(3).toList();

  /// Só o resumo: a lista inteira fica no isolate do índice ([insightList]).
  Recommendation.summary(
    this.kind, {
    required this.size,
    required this.count,
    this.preview = const [],
    this.breakdown = const [],
    this.estimate,
  }) : items = const [];

  final RecKind kind;

  /// O que a revisão mostra para apagar, quando a lista veio inteira (ver [Recommendation.new]).
  final List<AnalysisItem> items;

  /// Os 3 primeiros (maiores) para o card.
  final List<AnalysisItem> preview;
  final List<FolderShare> breakdown;

  /// Duplicados ainda não conferidos: (bytes, arquivos) possíveis. Não entra no total a liberar.
  final (int, int)? estimate;

  final int size;
  final int count;
}

class Insights {
  const Insights(
    this.recommendations,
    this.apkFiles, {
    this.recent = (count: 0, size: 0, newest: const []),
    this.appFolders = const [],
    this.freeable = 0,
  });
  final List<Recommendation> recommendations; // resumos; as listas ficam no isolate do índice
  final List<AnalysisItem> apkFiles; // os 300 maiores .apk soltos: a UI confere quais já estão instalados
  final RecentSummary recent; // card "Criados recentemente"
  final List<AppFolder> appFolders; // card "Pastas de apps"
  final int freeable; // [freeableTotal] das listas do índice e da limpeza
}

/// Pastas de sistema, de apps e de projetos ficam fora das sugestões de arquivos "esquecidos".
const _protected = {'android', 'windows', 'program files', 'program files (x86)', 'programdata', 'appdata'};

bool _skipDir(String name) {
  final n = name.toLowerCase();
  return n.startsWith('.') || _protected.contains(n) || devFolderNames.contains(n);
}

/// Junta em [out] os arquivos (não vazios) sob [node] aceitos por [keep]; [enter] decide em quais
/// subpastas descer.
void _gather(
  HitsBuilder out,
  IndexDir node,
  String path,
  bool Function(DirFiles f, int i) keep, {
  bool Function(IndexDir d, String path)? enter,
}) {
  void visit(IndexDir d, String p) {
    for (var i = 0; i < d.files.length; i++) {
      if (d.files.sizes[i] > 0 && keep(d.files, i)) out.add(d, p, i);
    }
    for (final c in d.dirs) {
      final cp = joinPath(p, c.name);
      if (enter == null || enter(c, cp)) visit(c, cp);
    }
  }

  visit(node, path);
}

FileHits _collect(
  IndexDir node,
  String path,
  bool Function(DirFiles f, int i) keep, {
  bool Function(IndexDir d, String path)? enter,
}) {
  final out = HitsBuilder();
  _gather(out, node, path, keep, enter: enter);
  return out.done(FileHits.bySize);
}

/// Pastas (fora das protegidas) cujo nome está em [names], até [maxDepth] abaixo de [node]. Não desce
/// dentro de uma pasta encontrada (evita contar duas vezes).
List<(IndexDir, String)> _findDirs(IndexDir node, String path, Set<String> names, {int maxDepth = 64}) {
  final out = <(IndexDir, String)>[];
  void visit(IndexDir d, String p, int depth) {
    for (final c in d.dirs) {
      final cp = joinPath(p, c.name);
      if (names.contains(c.name.toLowerCase())) {
        out.add((c, cp));
      } else if (depth < maxDepth && !_skipDir(c.name)) {
        visit(c, cp, depth + 1);
      }
    }
  }

  visit(node, path, 1);
  return out;
}

FileHits _under(List<(IndexDir, String)> dirs, bool Function(DirFiles f, int i) keep) {
  final out = HitsBuilder();
  for (final (d, p) in dirs) {
    _gather(out, d, p, keep);
  }
  return out.done(FileHits.bySize);
}

/// Onde procurar arquivos grandes para liberar: fora de sistema, projetos e dados de jogos e apps (Android/data e obb),
/// que quebram sem o arquivo. Android/media fica: é onde estão os vídeos do WhatsApp.
bool _mayFree(IndexDir d, String path) {
  final name = d.name.toLowerCase();
  if (name == 'android') return true;
  if (baseName(parentOf(path)).toLowerCase() == 'android' && (name == 'data' || name == 'obb')) return false;
  return !_protected.contains(name) && !devFolderNames.contains(name);
}

FileHits largeFiles(StorageIndex idx, String root, {int minBytes = largeFileBytes}) {
  final node = idx.nodeAt(root);
  return node == null ? FileHits.none : _collect(node, root, (f, i) => f.sizes[i] >= minBytes, enter: _mayFree);
}

FileHits largeVideos(IndexDir node, String root) => _collect(
  node,
  root,
  (f, i) => f.kinds[i] == FileKind.video.index && f.sizes[i] >= largeVideoBytes,
  enter: _mayFree,
);

/// Arquivos nas pastas Download/Downloads (até 3 níveis, ex.: C:\Users\Ana\Downloads) sem
/// alteração há [oldDownloadDays] dias.
FileHits oldDownloads(IndexDir node, String root, DateTime now) {
  final cutoff = now.subtract(const Duration(days: oldDownloadDays)).millisecondsSinceEpoch;
  return _under(_findDirs(node, root, const {'download', 'downloads'}, maxDepth: 3), (f, i) => f.mtimes[i] < cutoff);
}

FileHits screenshots(IndexDir node, String root) {
  final media = {FileKind.image.index, FileKind.video.index};
  return _under(
    _findDirs(node, root, const {'screenshots', 'screenshot', 'capturas de tela', 'screen recordings'}),
    (f, i) => media.contains(f.kinds[i]),
  );
}

/// Pastas de mídia dos mensageiros (atuais em Android/media e as antigas na raiz).
const messengerFolders = [
  'Android/media/com.whatsapp/WhatsApp/Media',
  'Android/media/com.whatsapp.w4b/WhatsApp Business/Media',
  'WhatsApp/Media',
  'WhatsApp Business/Media',
  'Android/media/org.telegram.messenger/Telegram',
  'Telegram',
];

/// Mídias dos mensageiros (maiores primeiro) e as subpastas ("WhatsApp Video"…) com o que foi enviado.
(FileHits, List<FolderShare>) messengerMedia(StorageIndex idx, String root) {
  final out = HitsBuilder();
  final shares = <FolderShare>[];
  for (final rel in messengerFolders) {
    var path = root;
    for (final part in rel.split('/')) {
      path = joinPath(path, part);
    }
    final base = idx.nodeAt(path);
    if (base == null) continue;
    _gather(out, base, path, (_, _) => true);
    for (final c in base.dirs) {
      if (c.size == 0) continue;
      final sent = c.dirs.where((s) => s.name.toLowerCase() == 'sent').fold(0, (t, s) => t + s.size);
      shares.add(FolderShare(c.name, joinPath(path, c.name), c.size, c.fileCount, sent: sent));
    }
  }
  shares.sort((a, b) => b.size.compareTo(a.size));
  return (out.done(FileHits.bySize), shares);
}

/// Sem alteração há [oldFileDays] dias e com mais de [oldFileBytes], fora de pastas de sistema/apps.
FileHits oldFiles(IndexDir node, String root, DateTime now) {
  final cutoff = now.subtract(const Duration(days: oldFileDays)).millisecondsSinceEpoch;
  return _collect(
    node,
    root,
    (f, i) => f.mtimes[i] < cutoff && f.sizes[i] > oldFileBytes,
    enter: (d, _) => !_skipDir(d.name),
  );
}

FileHits apkFiles(IndexDir node, String root) =>
    _collect(node, root, (f, i) => f.name(i).toLowerCase().endsWith('.apk'), enter: (d, _) => !_skipDir(d.name));

/// Arquivos (não vazios) sob [path], maiores primeiro (ex.: uma subpasta do WhatsApp).
FileHits filesUnder(StorageIndex idx, String path) {
  final node = idx.nodeAt(path);
  return node == null ? FileHits.none : _collect(node, path, (_, _) => true);
}

/// Possíveis duplicados pelo tamanho (sem ler nada): bytes das cópias extras e quantos arquivos.
(int, int) duplicateEstimate(IndexDir node) {
  final count = <int, int>{};
  void visit(IndexDir d) {
    for (var i = 0; i < d.files.length; i++) {
      final s = d.files.sizes[i];
      if (s >= dupeEstimateMinBytes) count[s] = (count[s] ?? 0) + 1;
    }
    d.dirs.forEach(visit);
  }

  visit(node);
  var bytes = 0, files = 0;
  for (final MapEntry(key: size, value: n) in count.entries) {
    if (n < 2) continue;
    bytes += size * (n - 1);
    files += n;
  }
  return (bytes, files);
}

/// Listas completas da última análise, no isolate do índice: revisar, paginar e somar o total a
/// liberar sem recalcular. Valem só para a geração em que foram feitas.
class _Lists {
  _Lists(this.junk, this.byKind);
  final List<JunkGroup> junk;
  final Map<RecKind, Iterable<AnalysisItem>> byKind;
}

Recommendation _summary(RecKind kind, Iterable<AnalysisItem> all, {List<FolderShare> breakdown = const []}) =>
    switch (all) {
      final FileHits h => Recommendation.summary(
        kind,
        size: h.totalBytes,
        count: h.length,
        preview: h.page(0, 3),
        breakdown: breakdown,
      ),
      _ => Recommendation.summary(
        kind,
        size: all.fold(0, (s, i) => s + i.size),
        count: all.length,
        preview: all.take(3).toList(),
        breakdown: breakdown,
      ),
    };

/// Todas as recomendações que saem do índice e da limpeza. Roda no isolate do índice
/// ([insightsQuery]): devolve só resumos e guarda as listas lá ([insightList], [cachedJunk]).
Insights computeInsights(
  StorageIndex idx,
  String root, {
  List<String> cacheDirs = const [],
  Map<String, String> apps = const {}, // pacote -> nome dos apps instalados
  DateTime? now,
  Report? report,
}) {
  final node = idx.nodeAt(root);
  if (node == null) return const Insights([], []);
  final at = now ?? DateTime.now();
  final junk = findJunk(root, cacheDirs, report ?? (_) {}, installed: apps.keys.toSet(), rootFiles: idx.files(root));
  final (messengers, shares) = messengerMedia(idx, root);
  final lists = _Lists(junk, {
    RecKind.junk: [
      for (final g in junk)
        if (g.kind != JunkKind.apks) ...g.items,
    ],
    RecKind.large: largeFiles(idx, root),
    RecKind.videos: largeVideos(node, root),
    RecKind.oldDownloads: oldDownloads(node, root, at),
    RecKind.screenshots: screenshots(node, root),
    RecKind.messengers: messengers,
    RecKind.oldFiles: oldFiles(node, root, at),
  });
  pin(idx, 'insights:$root', lists);
  final estimate = duplicateEstimate(node);
  return Insights(
    [
      for (final MapEntry(:key, :value) in lists.byKind.entries)
        _summary(key, value, breakdown: key == RecKind.messengers ? shares : const []),
      Recommendation.summary(RecKind.duplicates, size: estimate.$1, count: estimate.$2, estimate: estimate),
    ],
    apkFiles(node, root).page(0, 300),
    recent: recentSummary(idx, root, now: at),
    appFolders: appFolders(idx, root, apps: apps),
    freeable: _freeable(lists, const []),
  );
}

/// [computeInsights] no isolate do índice, com progresso da limpeza.
IndexQuery<Insights> insightsQuery(String root, List<String> cacheDirs, Map<String, String> apps) =>
    (idx, ctx) => computeInsights(idx, root, cacheDirs: cacheDirs, apps: apps, report: ctx.report);

/// Lista completa de um card (maiores primeiro). Usa a da última análise desta geração; sem ela,
/// recalcula (a limpeza não: ela lê pastas fora do índice).
Iterable<AnalysisItem> insightList(StorageIndex idx, String root, RecKind kind) {
  final have = pinnedIn<_Lists>(idx, 'insights:$root')?.byKind[kind];
  if (have != null) return have;
  final node = idx.nodeAt(root);
  if (node == null) return const [];
  final now = DateTime.now();
  return switch (kind) {
    RecKind.large => largeFiles(idx, root),
    RecKind.videos => largeVideos(node, root),
    RecKind.oldDownloads => oldDownloads(node, root, now),
    RecKind.screenshots => screenshots(node, root),
    RecKind.messengers => messengerMedia(idx, root).$1,
    RecKind.oldFiles => oldFiles(node, root, now),
    _ => const [],
  };
}

/// Limpeza com o índice: a da última análise desta geração ou uma nova (só as pastas de cache são lidas).
IndexQuery<List<JunkGroup>> junkQuery(String root, List<String> cacheDirs, Set<String> installed) =>
    (idx, ctx) =>
        cachedJunk(idx, root) ??
        findJunk(root, cacheDirs, ctx.report, installed: installed, rootFiles: idx.files(root));

/// Resultado da limpeza já calculado para esta geração (a tela de limpeza evita varrer de novo).
/// O que foi apagado desde então fica de fora.
List<JunkGroup>? cachedJunk(StorageIndex idx, String root) {
  final junk = pinnedIn<_Lists>(idx, 'insights:$root')?.junk;
  if (junk == null) return null;
  // Uma listagem por pasta, e não uma consulta por item: as miniaturas podem ser dezenas de milhares numa pasta só.
  final names = <String, Set<String>>{};
  Set<String> namesIn(String dir) {
    try {
      return {for (final e in Directory(dir).listSync(followLinks: false)) baseName(e.path)};
    } on FileSystemException {
      return const {};
    }
  }

  bool exists(AnalysisItem i) => (names[parentOf(i.path)] ??= namesIn(parentOf(i.path))).contains(baseName(i.path));
  return [
    for (final g in junk)
      if (g.items.where(exists).toList() case final left when left.isNotEmpty) JunkGroup(g.kind, left),
  ];
}

/// Total a liberar com [extras] (lixeira, APKs instalados, duplicados conferidos) somados às listas
/// da última análise, sem repetir arquivos. null se a análise desta geração não estiver mais lá.
int? freeableWith(StorageIndex idx, String root, List<AnalysisItem> extras) {
  final lists = pinnedIn<_Lists>(idx, 'insights:$root');
  return lists == null ? null : _freeable(lists, extras);
}

int _freeable(_Lists lists, List<AnalysisItem> extras) => freeableTotal([
  ...lists.byKind.values.whereType<List<AnalysisItem>>().expand((l) => l),
  ...extras,
], lists.byKind.values.whereType<FileHits>());

/// Visíveis (com algo a mostrar), maiores primeiro.
List<Recommendation> ranked(Iterable<Recommendation> recs) =>
    recs.where((r) => r.size > 0 && r.count > 0).toList()..sort((a, b) => b.size.compareTo(a.size));

/// Total a liberar somando listas completas ([Recommendation.items]); duplicados ainda não
/// conferidos ficam de fora.
int freeableBytes(Iterable<Recommendation> recs) => freeableTotal([
  for (final r in recs)
    if (r.estimate == null) ...r.items,
], const []);

/// Soma sem contar o mesmo arquivo duas vezes (um vídeo antigo e grande aparece em três cards).
/// Pastas inteiras em [loose] (restos de apps) cobrem os arquivos dentro delas. [hits] são
/// conferidos por (pasta, posição): nenhum caminho é montado, salvo onde [loose] tem arquivos.
int freeableTotal(List<AnalysisItem> loose, Iterable<FileHits> hits) {
  final dirs = <String>{};
  var total = 0;
  for (final d in loose.where((i) => i.isDir).toList()..sort((a, b) => a.path.length.compareTo(b.path.length))) {
    if (_inAny(dirs, d.path) || !dirs.add(d.path)) continue;
    total += d.size;
  }
  final seen = <String>{};
  for (final f in loose.where((i) => !i.isDir)) {
    if (_inAny(dirs, f.path) || !seen.add(f.path)) continue;
    total += f.size;
  }
  final looseParents = {for (final f in seen) parentOf(f)};
  final covered = <String, bool>{};
  final taken = Map<IndexDir, Set<int>>.identity();
  for (final h in hits) {
    for (var k = 0; k < h.length; k++) {
      final p = h.dirPath(k);
      if (covered[p] ??= dirs.contains(p) || _inAny(dirs, p)) continue;
      if (!(taken[h.dir(k)] ??= {}).add(h.fileIndex(k))) continue;
      if (looseParents.contains(p) && seen.contains(joinPath(p, h.name(k)))) continue;
      total += h.size(k);
    }
  }
  return total;
}

bool _inAny(Set<String> dirs, String path) {
  if (dirs.isEmpty) return false;
  for (var p = parentOf(path); p.isNotEmpty; p = parentOf(p)) {
    if (dirs.contains(p)) return true;
    if (parentOf(p) == p) break; // chegou à raiz do disco
  }
  return false;
}

/// Categorias da barra da Análise, na ordem da legenda.
const usageKinds = [
  FileKind.image,
  FileKind.video,
  FileKind.audio,
  FileKind.document,
  FileKind.archive,
  FileKind.apk,
  FileKind.other,
];

/// Fatias da barra: bytes por categoria ("Código e dados" entra em Outros) e, com [used] (uso real
/// do volume), "Sistema e apps" = o que o volume usa além do que foi indexado (nunca negativo).
/// Sistema vem por último com tipo null.
List<(FileKind?, int)> usageBreakdown(Map<FileKind, int> byKind, {int? used}) {
  int of(FileKind k) => byKind[k] ?? 0;
  final slices = [for (final k in usageKinds) (k, k == FileKind.other ? of(k) + of(FileKind.code) : of(k))];
  final indexed = byKind.values.fold(0, (a, b) => a + b);
  return [
    for (final s in slices)
      if (s.$2 > 0) s,
    if (used != null && used > indexed) (null, used - indexed),
  ];
}
