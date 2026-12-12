import 'analysis.dart';
import 'file_kinds.dart';
import 'fs.dart';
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
  Recommendation(this.kind, this.items, {this.breakdown = const [], this.estimate});

  final RecKind kind;

  /// O que a revisão mostra para apagar (na limpeza, pastas inteiras de restos de apps).
  final List<AnalysisItem> items;
  final List<FolderShare> breakdown;

  /// Duplicados ainda não conferidos: (bytes, arquivos) possíveis. Não entra no total a liberar.
  final (int, int)? estimate;

  late final int size = estimate?.$1 ?? items.fold(0, (s, i) => s + i.size);
  int get count => estimate?.$2 ?? items.length;
}

class Insights {
  const Insights(
    this.recommendations,
    this.junk,
    this.apkFiles, {
    this.recent = (count: 0, size: 0, newest: const []),
    this.appFolders = const [],
  });
  final List<Recommendation> recommendations;
  final List<JunkGroup> junk; // resultado completo da limpeza (a tela de limpeza reaproveita)
  final List<AnalysisItem> apkFiles; // .apk soltos: a UI confere quais já estão instalados
  final RecentSummary recent; // card "Criados recentemente"
  final List<AppFolder> appFolders; // card "Pastas de apps"
}

/// Pastas de sistema, de apps e de projetos ficam fora das sugestões de arquivos "esquecidos".
const _protected = {'android', 'windows', 'program files', 'program files (x86)', 'programdata', 'appdata'};

bool _skipDir(String name) {
  final n = name.toLowerCase();
  return n.startsWith('.') || _protected.contains(n) || devFolderNames.contains(n);
}

AnalysisItem _item(IndexDir d, String dirPath, int i) => AnalysisItem(
  path: joinPath(dirPath, d.files.name(i)),
  size: d.files.sizes[i],
  modified: DateTime.fromMillisecondsSinceEpoch(d.files.mtimes[i]),
);

/// Arquivos (não vazios) sob [node] aceitos por [keep]; [enter] decide em quais subpastas descer.
List<AnalysisItem> _collect(
  IndexDir node,
  String path,
  bool Function(DirFiles f, int i) keep, {
  bool Function(IndexDir d)? enter,
}) {
  final out = <AnalysisItem>[];
  void visit(IndexDir d, String p) {
    for (var i = 0; i < d.files.length; i++) {
      if (d.files.sizes[i] > 0 && keep(d.files, i)) out.add(_item(d, p, i));
    }
    for (final c in d.dirs) {
      if (enter == null || enter(c)) visit(c, joinPath(p, c.name));
    }
  }

  visit(node, path);
  return out..sort((a, b) => b.size.compareTo(a.size));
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

List<AnalysisItem> _under(List<(IndexDir, String)> dirs, bool Function(DirFiles f, int i) keep) =>
    [for (final (d, p) in dirs) ..._collect(d, p, keep)]..sort((a, b) => b.size.compareTo(a.size));

List<AnalysisItem> largeVideos(IndexDir node, String root) =>
    _collect(node, root, (f, i) => f.kinds[i] == FileKind.video.index && f.sizes[i] >= largeVideoBytes);

/// Arquivos nas pastas Download/Downloads (até 3 níveis, ex.: C:\Users\Ana\Downloads) sem
/// alteração há [oldDownloadDays] dias.
List<AnalysisItem> oldDownloads(IndexDir node, String root, DateTime now) {
  final cutoff = now.subtract(const Duration(days: oldDownloadDays)).millisecondsSinceEpoch;
  return _under(_findDirs(node, root, const {'download', 'downloads'}, maxDepth: 3), (f, i) => f.mtimes[i] < cutoff);
}

List<AnalysisItem> screenshots(IndexDir node, String root) {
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

Recommendation messengerMedia(StorageIndex idx, String root) {
  final items = <AnalysisItem>[];
  final shares = <FolderShare>[];
  for (final rel in messengerFolders) {
    var path = root;
    for (final part in rel.split('/')) {
      path = joinPath(path, part);
    }
    final base = idx.nodeAt(path);
    if (base == null) continue;
    items.addAll(_collect(base, path, (_, _) => true));
    for (final c in base.dirs) {
      if (c.size == 0) continue;
      final sent = c.dirs.where((s) => s.name.toLowerCase() == 'sent').fold(0, (t, s) => t + s.size);
      shares.add(FolderShare(c.name, joinPath(path, c.name), c.size, c.fileCount, sent: sent));
    }
  }
  items.sort((a, b) => b.size.compareTo(a.size));
  shares.sort((a, b) => b.size.compareTo(a.size));
  return Recommendation(RecKind.messengers, items, breakdown: shares);
}

/// Sem alteração há [oldFileDays] dias e com mais de [oldFileBytes], fora de pastas de sistema/apps.
List<AnalysisItem> oldFiles(IndexDir node, String root, DateTime now) {
  final cutoff = now.subtract(const Duration(days: oldFileDays)).millisecondsSinceEpoch;
  return _collect(
    node,
    root,
    (f, i) => f.mtimes[i] < cutoff && f.sizes[i] > oldFileBytes,
    enter: (d) => !_skipDir(d.name),
  );
}

List<AnalysisItem> apkFiles(IndexDir node, String root) =>
    _collect(node, root, (f, i) => f.name(i).toLowerCase().endsWith('.apk'), enter: (d) => !_skipDir(d.name));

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

/// Todas as recomendações que saem do índice e da limpeza. Roda num isolate ([insightsJob]).
Insights computeInsights(
  StorageIndex idx,
  String root, {
  List<String> cacheDirs = const [],
  Map<String, String> apps = const {}, // pacote -> nome dos apps instalados
  DateTime? now,
  Report? report,
}) {
  final node = idx.nodeAt(root);
  if (node == null) return const Insights([], [], []);
  final at = now ?? DateTime.now();
  final junk = findJunk(root, cacheDirs, report ?? (_) {}, installed: apps.keys.toSet(), rootFiles: idx.files(root));
  final recs = [
    Recommendation(RecKind.junk, [
      for (final g in junk)
        if (g.title != junkApkGroupTitle) ...g.items,
    ]),
    Recommendation(RecKind.duplicates, const [], estimate: duplicateEstimate(node)),
    Recommendation(RecKind.large, idx.largest(root, minBytes: largeFileBytes, limit: 10000)),
    Recommendation(RecKind.videos, largeVideos(node, root)),
    Recommendation(RecKind.oldDownloads, oldDownloads(node, root, at)),
    Recommendation(RecKind.screenshots, screenshots(node, root)),
    messengerMedia(idx, root),
    Recommendation(RecKind.oldFiles, oldFiles(node, root, at)),
  ];
  return Insights(
    recs,
    junk,
    apkFiles(node, root),
    recent: recentSummary(idx, root, now: at),
    appFolders: appFolders(idx, root, apps: apps),
  );
}

Job<Insights> insightsJob(StorageIndex idx, String root, List<String> cacheDirs, Map<String, String> apps) =>
    Job.start((r) => computeInsights(idx, root, cacheDirs: cacheDirs, apps: apps, report: r));

/// Visíveis (com algo a mostrar), maiores primeiro.
List<Recommendation> ranked(Iterable<Recommendation> recs) =>
    recs.where((r) => r.size > 0 && r.count > 0).toList()..sort((a, b) => b.size.compareTo(a.size));

/// Total a liberar somando as recomendações sem contar o mesmo arquivo duas vezes (um vídeo antigo e
/// grande aparece em três cards). Pastas inteiras (restos de apps) cobrem os arquivos dentro delas.
/// Duplicados ainda não conferidos ficam de fora.
int freeableBytes(Iterable<Recommendation> recs) {
  final items = [
    for (final r in recs)
      if (r.estimate == null) ...r.items,
  ];
  final dirs = <String>{};
  var total = 0;
  for (final d in items.where((i) => i.isDir).toList()..sort((a, b) => a.path.length.compareTo(b.path.length))) {
    if (_inAny(dirs, d.path) || !dirs.add(d.path)) continue;
    total += d.size;
  }
  final seen = <String>{};
  for (final f in items.where((i) => !i.isDir)) {
    if (_inAny(dirs, f.path) || !seen.add(f.path)) continue;
    total += f.size;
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
