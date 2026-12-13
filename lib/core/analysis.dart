import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'file_memo.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'jobs.dart';
import 'search_filter.dart';
import 'trash.dart';
import '../l10n/l10n.dart';

/// Estas funções rodam dentro de um isolate (ver [Job]); por isso usam I/O síncrono.

const skipDirNames = {trashFolderName, 'System Volume Information', r'$Recycle.Bin', r'$RECYCLE.BIN'};
const partialHashBytes = 64 * 1024;

class AnalysisItem {
  const AnalysisItem({
    required this.path,
    required this.size,
    this.isDir = false,
    this.count = 1,
    this.modified,
    this.label,
    this.group = 0,
    this.snippet,
  });

  final String path;
  final int size;
  final bool isDir;
  final int count;
  final DateTime? modified;
  final String? label; // nome exibido quando não é um caminho (ex.: categoria)
  final int group; // grupo de duplicados (0 = nenhum)
  final String? snippet; // trecho encontrado na busca por conteúdo

  String get name => label ?? baseName(path);
}

/// Percorre arquivos sem seguir links/junctions (evita loops e contagem dupla).
Iterable<(String, FileStat)> walkFiles(String root, Report report) sync* {
  final stack = [root];
  var seen = 0;
  while (stack.isNotEmpty) {
    final dir = stack.removeLast();
    List<FileSystemEntity> list;
    try {
      list = Directory(dir).listSync(followLinks: false);
    } on FileSystemException {
      continue;
    }
    for (final e in list) {
      if (e is Directory) {
        if (!skipDirNames.contains(baseName(e.path))) stack.add(e.path);
      } else if (e is File) {
        FileStat st;
        try {
          st = e.statSync();
        } on FileSystemException {
          continue;
        }
        report(++seen);
        yield (e.path, st);
      }
    }
  }
}

/// Busca dentro de arquivos de texto (até 4 MB cada). Devolve o trecho ao redor da 1ª ocorrência.
List<AnalysisItem> searchContent(String folder, String query, Report report, {int limit = 300}) {
  final q = query.toLowerCase();
  final out = <AnalysisItem>[];
  for (final (path, st) in walkFiles(folder, report)) {
    if (out.length >= limit) break;
    if (st.size > 4 * 1024 * 1024 || !FileKind.textExts.contains(extensionOf(path))) continue;
    String text;
    try {
      text = utf8.decode(File(path).readAsBytesSync(), allowMalformed: true);
    } on FileSystemException {
      continue;
    }
    final at = text.toLowerCase().indexOf(q);
    if (at < 0) continue;
    final start = max(0, at - 40), end = min(text.length, at + q.length + 60);
    final snippet =
        '${start > 0 ? '…' : ''}${text.substring(start, end).replaceAll(RegExp(r'\s+'), ' ').trim()}'
        '${end < text.length ? '…' : ''}';
    out.add(AnalysisItem(path: path, size: st.size, modified: st.modified, snippet: snippet));
  }
  return out;
}

/// Busca recursiva por nome (sem diferenciar maiúsculas). Inclui pastas, salvo se [filter] pedir tipo/tamanho.
List<AnalysisItem> searchByName(
  String folder,
  String query,
  Report report, {
  int limit = 3000,
  SearchFilter filter = const SearchFilter(),
}) {
  final now = DateTime.now();
  final q = query.toLowerCase();
  final out = <AnalysisItem>[];
  final stack = [folder];
  var seen = 0;
  while (stack.isNotEmpty && out.length < limit) {
    List<FileSystemEntity> list;
    try {
      list = Directory(stack.removeLast()).listSync(followLinks: false);
    } on FileSystemException {
      continue;
    }
    for (final e in list) {
      report(++seen);
      final name = baseName(e.path);
      final isDir = e is Directory;
      if (isDir && !skipDirNames.contains(name)) stack.add(e.path);
      if (!name.toLowerCase().contains(q)) continue;
      try {
        final st = e.statSync();
        final size = isDir ? 0 : st.size;
        if (!filter.matches(path: e.path, isDir: isDir, size: size, modified: st.modified, now: now)) continue;
        out.add(AnalysisItem(path: e.path, size: size, isDir: isDir, modified: st.modified));
      } on FileSystemException {
        continue;
      }
    }
  }
  return out;
}

/// Itens de "Recentes" que passam em [f] (tipo, tamanho, data); sem filtro, a própria lista.
Iterable<AnalysisItem> filterRecent(Iterable<AnalysisItem> items, SearchFilter f, {DateTime? now}) => f.isEmpty
    ? items
    : [
        for (final i in items)
          if (f.matches(path: i.path, isDir: false, size: i.size, modified: i.modified ?? DateTime(0), now: now)) i,
      ];

/// Bytes, arquivos e pastas de [paths], somando o conteúdo das pastas (sem seguir links). As próprias
/// pastas de [paths] entram na contagem de pastas.
(int bytes, int files, int dirs) treeStats(List<String> paths, Report report) {
  var bytes = 0, files = 0, dirs = 0;
  final stack = <String>[];
  void visit(String path, FileSystemEntityType type) {
    if (type == FileSystemEntityType.directory) {
      dirs++;
      stack.add(path);
    } else if (type == FileSystemEntityType.file) {
      try {
        bytes += File(path).lengthSync();
        files++;
      } on FileSystemException {
        // Sem acesso: fica fora da soma.
      }
      report(files);
    }
  }

  for (final p in paths) {
    visit(p, FileSystemEntity.typeSync(p, followLinks: false));
  }
  while (stack.isNotEmpty) {
    final dir = stack.removeLast();
    try {
      for (final e in Directory(dir).listSync(followLinks: false)) {
        visit(
          e.path,
          e is Directory
              ? FileSystemEntityType.directory
              : (e is File ? FileSystemEntityType.file : FileSystemEntityType.link),
        );
      }
    } on FileSystemException {
      // Subpasta protegida: segue com o que deu para contar.
    }
  }
  return (bytes, files, dirs);
}

String fileHash(String path, {int? limit}) {
  final raf = File(path).openSync();
  try {
    final sink = _DigestSink();
    final input = sha256.startChunkedConversion(sink);
    var remaining = limit ?? raf.lengthSync();
    while (remaining > 0) {
      final chunk = raf.readSync(min(1 << 20, remaining));
      if (chunk.isEmpty) break;
      input.add(chunk);
      remaining -= chunk.length;
    }
    input.close();
    return sink.value.toString();
  } finally {
    raf.closeSync();
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

List<List<String>> _groups(Iterable<(Object, String)> keyed) {
  final map = <Object, List<String>>{};
  for (final (k, p) in keyed) {
    (map[k] ??= []).add(p);
  }
  return [
    for (final g in map.values)
      if (g.length > 1) g,
  ];
}

Iterable<(Object, String)> _hashed(
  Iterable<String> paths,
  Map<String, int> sizeOf,
  int? limit,
  Report report,
  FileMemo memo,
) sync* {
  var n = 0;
  for (final p in paths) {
    String h;
    try {
      h = memo.of(p, () => fileHash(p, limit: limit), kind: '${limit ?? 'full'}');
    } on FileSystemException {
      continue;
    }
    report(++n);
    yield ('${sizeOf[p]}:$h', p);
  }
}

/// Grupos de arquivos com conteúdo idêntico (SHA-256), maiores primeiro, entre os [candidates]
/// (ex.: os grupos de mesmo tamanho do índice). Em cada grupo a cópia mais antiga vem primeiro: é a
/// que a limpeza mantém.
/// [memoDir]: onde guardar os hashes, para a próxima vez só ler o que mudou.
List<AnalysisItem> findDuplicates(Iterable<AnalysisItem> candidates, Report report, {String? memoDir}) {
  final memo = FileMemo.open(memoDir, 'duplicates');
  final sizeOf = <String, int>{}, mtime = <String, DateTime>{};
  for (final c in candidates) {
    if (c.size > 0 && !c.isDir) {
      sizeOf[c.path] = c.size;
      mtime[c.path] = c.modified ?? DateTime(0);
    }
  }
  final sameSize = _groups(sizeOf.entries.map((e) => (e.value, e.key)));
  final partial = _groups(_hashed(sameSize.expand((g) => g), sizeOf, partialHashBytes, report, memo));
  final small = partial.where((g) => sizeOf[g.first]! <= partialHashBytes);
  final big = partial.where((g) => sizeOf[g.first]! > partialHashBytes).expand((g) => g);
  final full = _groups(_hashed(big, sizeOf, null, report, memo));
  memo.save();
  final groups = [...small, ...full]..sort((a, b) => sizeOf[b.first]!.compareTo(sizeOf[a.first]!));
  final out = <AnalysisItem>[];
  for (final (i, g) in groups.indexed) {
    g.sort((a, b) {
      final byDate = mtime[a]!.compareTo(mtime[b]!);
      return byDate != 0 ? byDate : a.compareTo(b); // desempate estável: List.sort não é estável
    });
    for (final p in g) {
      out.add(AnalysisItem(path: p, size: sizeOf[p]!, modified: mtime[p], group: i + 1, count: g.length));
    }
  }
  return out;
}

/// Pastas onde cópias idênticas são esperadas; remover uma quebra o projeto/ambiente.
/// "android" cobre Android/data|media|obb: arquivos de outros apps que eles esperam encontrar.
const devFolderNames = {'.git', '.svn', '.hg', 'node_modules', '.venv', 'venv', 'site-packages', '.gradle', 'android'};

bool isInDevFolder(String path) => path.split(RegExp(r'[\\/]')).any((p) => devFolderNames.contains(p.toLowerCase()));

/// Qual cópia de cada grupo de duplicados fica (smart select, como no ES).
enum KeepRule {
  oldest,
  newest,
  shortestPath,
  inFolder;

  String get label => switch (this) {
    oldest => currentL10n.coreKeepOldest,
    newest => currentL10n.coreKeepNewest,
    shortestPath => currentL10n.coreKeepShortestPath,
    inFolder => currentL10n.coreKeepInFolder,
  };
}

/// Grupo -> caminho da cópia que fica, segundo [rule] ([folder] para [KeepRule.inFolder]; sem cópia
/// nela, fica a mais antiga). A lista vem com a mais antiga primeiro; um grupo só com cópias
/// protegidas fica sem entrada (e nada dele é removido).
Map<int, String> duplicateKeepers(List<AnalysisItem> dupes, {KeepRule rule = KeepRule.oldest, String? folder}) {
  final groups = <int, List<AnalysisItem>>{};
  for (final d in dupes) {
    if (!isInDevFolder(d.path)) (groups[d.group] ??= []).add(d);
  }
  AnalysisItem pick(List<AnalysisItem> g) => switch (rule) {
    KeepRule.oldest => g.first,
    // reduce mantém o primeiro nos empates: a ordem de entrada desempata.
    KeepRule.newest => g.reduce((a, b) => (b.modified ?? DateTime(0)).isAfter(a.modified ?? DateTime(0)) ? b : a),
    KeepRule.shortestPath => g.reduce((a, b) => b.path.length < a.path.length ? b : a),
    KeepRule.inFolder => g.firstWhere((d) => folder != null && isWithin(folder, d.path), orElse: () => g.first),
  };
  return {for (final e in groups.entries) e.key: pick(e.value).path};
}

/// Cópias extras a remover: em cada grupo mantém a escolhida por [rule] FORA de pastas de projeto
/// (que nunca são tocadas). Com [selected] vazio, vale para todos os grupos.
List<AnalysisItem> planDuplicateRemoval(
  List<AnalysisItem> dupes, {
  Set<String> selected = const {},
  KeepRule rule = KeepRule.oldest,
  String? folder,
}) {
  final keep = duplicateKeepers(dupes, rule: rule, folder: folder);
  return [
    for (final d in dupes)
      if (keep.containsKey(d.group) &&
          keep[d.group] != d.path &&
          (selected.isEmpty || selected.contains(d.path)) &&
          !isInDevFolder(d.path))
        d,
  ];
}

/// Título do grupo de APKs da limpeza (a Análise mostra os APKs num card próprio).
String get junkApkGroupTitle => currentL10n.coreJunkApksTitle;

/// Tipo do grupo da limpeza. O texto sai do tipo na hora de mostrar: os grupos são montados em isolates,
/// onde o idioma do app não está carregado.
enum JunkKind { leftovers, thumbs, cache, loose, apks }

class JunkGroup {
  const JunkGroup(this.kind, this.items, {this.preselect = false});
  final JunkKind kind;
  final List<AnalysisItem> items;
  String get title => switch (kind) {
    JunkKind.leftovers => currentL10n.coreJunkLeftoversTitle,
    JunkKind.thumbs => currentL10n.coreJunkThumbsTitle,
    JunkKind.cache => currentL10n.coreJunkCacheTitle,
    JunkKind.loose => currentL10n.coreJunkLooseTitle,
    JunkKind.apks => currentL10n.coreJunkApksTitle,
  };
  String get description => switch (kind) {
    JunkKind.leftovers => currentL10n.coreJunkLeftoversDesc,
    JunkKind.thumbs => currentL10n.coreJunkThumbsDesc,
    JunkKind.cache => currentL10n.coreJunkCacheDesc,
    JunkKind.loose => currentL10n.coreJunkLooseDesc,
    JunkKind.apks => currentL10n.coreJunkApksDesc,
  };
  final bool preselect; // só cache de verdade vem marcado; o resto a pessoa revisa
  int get size => items.fold(0, (s, i) => s + i.size);
}

const _junkExts = {'tmp', 'temp', 'log', 'dmp', 'chk'};

/// Dados de outros apps e do sistema: nunca entram como "lixo" solto.
const _systemFolderNames = {'android', 'windows', 'program files', 'program files (x86)', 'programdata', 'appdata'};

bool _inSystemFolder(String path) =>
    path.split(RegExp(r'[\\/]')).any((p) => _systemFolderNames.contains(p.toLowerCase()));

/// Itens que costumam ser lixo. A UI pede confirmação; pastas de projeto e de sistema ficam de fora.
/// [installed]: pacotes instalados; vazio = não procura restos de apps desinstalados.
/// [rootFiles]: arquivos de [root] já conhecidos (do índice); sem eles, percorre o disco.
List<JunkGroup> findJunk(
  String root,
  List<String> cacheDirs,
  Report report, {
  Set<String> installed = const {},
  Iterable<AnalysisItem>? rootFiles,
}) {
  final thumbs = <AnalysisItem>[], cache = <AnalysisItem>[], loose = <AnalysisItem>[], apks = <AnalysisItem>[];
  final files =
      rootFiles ??
      walkFiles(root, report).map((f) => AnalysisItem(path: f.$1, size: f.$2.size, modified: f.$2.modified));
  for (final item in files) {
    final path = item.path;
    // .nomedia impede a galeria de indexar a pasta; apagá-lo faz miniaturas/cache aparecerem nela.
    if (isInDevFolder(path) || baseName(path) == '.nomedia') continue;
    final folders = path.split(RegExp(r'[\\/]'));
    if (folders.contains('.thumbnails')) {
      thumbs.add(item);
    } else if (folders.contains(partialDownloadsDir)) {
      // Um de hoje ainda pode ser retomado.
      if (item.modified case final m? when DateTime.now().difference(m).inDays >= 1) loose.add(item);
    } else if (_inSystemFolder(path.substring(root.length))) {
      // só abaixo da pasta escolhida
      continue;
    } else if (_junkExts.contains(extensionOf(path))) {
      loose.add(item);
    } else if (extensionOf(path) == 'apk') {
      apks.add(item);
    }
  }
  for (final dir in cacheDirs) {
    if (!Directory(dir).existsSync() || isWithin(root, dir)) continue;
    for (final (path, st) in walkFiles(dir, report)) {
      cache.add(AnalysisItem(path: path, size: st.size, modified: st.modified));
    }
  }
  final leftovers = <AnalysisItem>[];
  if (installed.isNotEmpty) {
    for (final sub in ['media', 'obb', 'data']) {
      final dir = Directory(joinPath(joinPath(root, 'Android'), sub));
      List<FileSystemEntity> apps;
      try {
        apps = dir.listSync(followLinks: false);
      } on FileSystemException {
        continue; // Android 11+ fecha data/obb para outros apps
      }
      for (final d in apps.whereType<Directory>()) {
        final pkg = baseName(d.path);
        if (!pkg.contains('.') || installed.contains(pkg)) continue;
        var size = 0;
        for (final (_, st) in walkFiles(d.path, report)) {
          size += st.size;
        }
        leftovers.add(AnalysisItem(path: d.path, size: size, isDir: true, label: '$pkg ($sub)'));
      }
    }
  }
  int bySize(AnalysisItem a, AnalysisItem b) => b.size.compareTo(a.size);
  return [
    JunkGroup(JunkKind.leftovers, leftovers..sort(bySize)),
    JunkGroup(JunkKind.thumbs, thumbs..sort(bySize), preselect: true),
    JunkGroup(JunkKind.cache, cache..sort(bySize), preselect: true),
    JunkGroup(JunkKind.loose, loose..sort(bySize)),
    JunkGroup(JunkKind.apks, apks..sort(bySize)),
  ].where((g) => g.items.isNotEmpty).toList();
}

/// Treemap "squarified" (Bruls et al.): [values] > 0 em ordem decrescente.
List<Rectangle<double>> squarify(List<double> values, Rectangle<double> area) {
  final total = values.fold<double>(0, (a, b) => a + b);
  if (total <= 0 || area.width <= 0 || area.height <= 0) return const [];
  final scale = area.width * area.height / total;
  final areas = [for (final v in values) v * scale];
  var x = area.left, y = area.top, w = area.width, h = area.height;
  final rects = <Rectangle<double>>[];
  double worst(List<double> row, double side) {
    final s = row.fold<double>(0, (a, b) => a + b);
    return row.map((r) => max(side * side * r / (s * s), s * s / (side * side * r))).reduce(max);
  }

  var i = 0;
  while (i < areas.length) {
    final side = min(w, h);
    final row = [areas[i++]];
    while (i < areas.length && worst([...row, areas[i]], side) <= worst(row, side)) {
      row.add(areas[i++]);
    }
    final s = row.fold<double>(0, (a, b) => a + b);
    if (w >= h) {
      final cw = s / h;
      var cy = y;
      for (final a in row) {
        rects.add(Rectangle(x, cy, cw, a / cw));
        cy += a / cw;
      }
      x += cw;
      w -= cw;
    } else {
      final rh = s / w;
      var cx = x;
      for (final a in row) {
        rects.add(Rectangle(cx, y, a / rh, rh));
        cx += a / rh;
      }
      y += rh;
      h -= rh;
    }
  }
  return rects;
}
