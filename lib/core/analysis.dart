import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'file_kinds.dart';
import 'name_query.dart';
import 'fs.dart';
import 'jobs.dart';
import 'search_filter.dart';
import '../l10n/l10n.dart';

/// Estas funções rodam dentro de um isolate (ver [Job]); por isso usam I/O síncrono.

const skipDirNames = {trashFolderName, 'System Volume Information', r'$Recycle.Bin', r'$RECYCLE.BIN'};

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
    this.marks = const [],
  });

  final String path;
  final int size;
  final bool isDir;
  final int count;
  final DateTime? modified;
  final String? label; // nome exibido quando não é um caminho (ex.: categoria)
  final int group; // grupo de duplicados (0 = nenhum)
  final String? snippet; // trecho encontrado na busca por conteúdo
  final List<List<double>> marks; // na busca no texto das fotos: os 4 cantos de cada linha achada, de 0 a 1

  String get name => label ?? baseName(path);
}

/// Ordem escolhida pela pessoa nas listas da Análise.
enum ItemSort {
  largest,
  smallest,
  newest,
  oldest,
  name;

  String get label => switch (this) {
    largest => currentL10n.sortLargest,
    smallest => currentL10n.sortSmallest,
    newest => currentL10n.analysisNewestFirst,
    oldest => currentL10n.sortOldest,
    name => currentL10n.name,
  };
}

List<AnalysisItem> sortItems(Iterable<AnalysisItem> items, ItemSort sort) {
  final list = items.toList();
  int date(AnalysisItem a, AnalysisItem b) => (a.modified ?? DateTime(0)).compareTo(b.modified ?? DateTime(0));
  switch (sort) {
    case ItemSort.largest:
      list.sort((a, b) => b.size.compareTo(a.size));
    case ItemSort.smallest:
      list.sort((a, b) => a.size.compareTo(b.size));
    case ItemSort.newest:
      list.sort((a, b) => date(b, a));
    case ItemSort.oldest:
      list.sort(date);
    case ItemSort.name:
      final keyed = [for (final i in list) (i.name.toLowerCase(), i)]..sort((a, b) => a.$1.compareTo(b.$1));
      return [for (final (_, i) in keyed) i];
  }
  return list;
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
  final q = NameQuery(query);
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
      if (!q.matches(name)) continue;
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
  return q.rank(out, (i) => i.name);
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

/// Pastas onde cópias idênticas são esperadas; remover uma quebra o projeto/ambiente.
/// "android" cobre Android/data|media|obb: arquivos de outros apps que eles esperam encontrar.
const devFolderNames = {'.git', '.svn', '.hg', 'node_modules', '.venv', 'venv', 'site-packages', '.gradle', 'android'};

bool isInDevFolder(String path) => path.split(RegExp(r'[\\/]')).any((p) => devFolderNames.contains(p.toLowerCase()));

/// Qual cópia de cada grupo de duplicados fica (smart select, como no ES).
enum KeepRule {
  oldest,
  newest,
  shortestPath,
  inFolder,
  largest,
  smallest;

  String get label => switch (this) {
    oldest => currentL10n.coreKeepOldest,
    newest => currentL10n.coreKeepNewest,
    shortestPath => currentL10n.coreKeepShortestPath,
    inFolder => currentL10n.coreKeepInFolder,
    largest => currentL10n.coreKeepLargest,
    smallest => currentL10n.coreKeepSmallest,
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
    KeepRule.largest => g.reduce((a, b) => b.size > a.size ? b : a),
    KeepRule.smallest => g.reduce((a, b) => b.size < a.size ? b : a),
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

/// Grupos em que [selected] leva todas as cópias: apagar a seleção não deixaria nenhuma.
int groupsWithoutSurvivor(List<AnalysisItem> grouped, Set<String> selected) {
  final left = <int, int>{};
  for (final i in grouped) {
    left[i.group] = (left[i.group] ?? 0) + (selected.contains(i.path) ? 0 : 1);
  }
  return left.values.where((n) => n == 0).length;
}

/// Arquivo na lixeira do Android (apagado por ele em até 30 dias) ou ainda sendo gravado: se contasse como a cópia que
/// fica, a outra iria embora e depois esta também.
bool isPendingOrTrashed(String path) {
  final name = baseName(path);
  return name.startsWith('.trashed-') || name.startsWith('.pending-');
}

/// Título do grupo de APKs da limpeza (a Análise mostra os APKs num card próprio).
String get junkApkGroupTitle => currentL10n.coreJunkApksTitle;

/// Tipo do grupo da limpeza. O texto sai do tipo na hora de mostrar: os grupos são montados em isolates,
/// onde o idioma do app não está carregado.
enum JunkKind {
  leftovers,
  thumbs,
  cache,
  loose,
  apks;

  /// Recriado sozinho quando faz falta: já vem marcado e é apagado de vez. O resto a pessoa revisa, e vai para a
  /// lixeira (restos de apps podem guardar conversas e backups).
  bool get disposable => this == thumbs || this == cache;
}

class JunkGroup {
  const JunkGroup(this.kind, this.items);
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
  int get size => items.fold(0, (s, i) => s + i.size);
}

const _junkExts = {'tmp', 'temp', 'log', 'dmp'};

/// Dados de outros apps e do sistema: nunca entram como "lixo" solto.
const _systemFolderNames = {'android', 'windows', 'program files', 'program files (x86)', 'programdata', 'appdata'};

/// O que a limpeza faz com os arquivos de uma pasta; calculado uma vez por pasta, não por arquivo.
enum _Place { skip, thumbs, partial, normal }

_Place _placeOf(String dir, String root, List<String> cacheDirs) {
  if (isInDevFolder(dir) || cacheDirs.any((c) => isWithin(c, dir))) return _Place.skip;
  // Pastas de sistema só abaixo da pasta escolhida.
  final below = dir.length > root.length ? dir.substring(root.length) : '';
  final folders = dir.split(RegExp(r'[\\/]'));
  if (below.split(RegExp(r'[\\/]')).any((p) => _systemFolderNames.contains(p.toLowerCase()))) return _Place.skip;
  if (folders.contains('.thumbnails')) return _Place.thumbs;
  return folders.contains(partialDownloadsDir) ? _Place.partial : _Place.normal;
}

/// Cache mais novo que isto pode estar em uso (instalador aberto, item do cofre aberto).
const cacheMinAge = Duration(days: 1);

/// Itens que costumam ser lixo. A UI pede confirmação; pastas de projeto e de sistema ficam de fora.
/// [installed]: pacotes instalados; vazio = não procura restos de apps desinstalados.
/// [rootFiles]: arquivos de [root] já conhecidos (do índice); sem eles, percorre o disco.
/// [minCacheAge]: arquivos de [cacheDirs] criados ou alterados há menos que isto ficam.
List<JunkGroup> findJunk(
  String root,
  List<String> cacheDirs,
  Report report, {
  Set<String> installed = const {},
  Iterable<AnalysisItem>? rootFiles,
  Duration minCacheAge = cacheMinAge,
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final thumbs = <AnalysisItem>[], cache = <AnalysisItem>[], loose = <AnalysisItem>[], apks = <AnalysisItem>[];
  final files =
      rootFiles ??
      walkFiles(root, report).map((f) => AnalysisItem(path: f.$1, size: f.$2.size, modified: f.$2.modified));
  final partialLimit = at.subtract(const Duration(days: partialDownloadDays));
  final places = <String, _Place>{};
  final inside = cacheDirs.where((c) => isWithin(root, c)).toList(); // contadas à parte, abaixo
  for (final item in files) {
    final path = item.path, name = baseName(path);
    // .nomedia impede a galeria de indexar a pasta; apagá-lo faz miniaturas/cache aparecerem nela.
    if (name == '.nomedia') continue;
    final dir = parentOf(path);
    switch (places[dir] ??= _placeOf(dir, root, inside)) {
      case _Place.skip:
        break;
      case _Place.thumbs:
        thumbs.add(item);
      case _Place.partial:
        // Antes disso o download ainda pode ser retomado.
        if (item.modified?.isBefore(partialLimit) ?? false) loose.add(item);
      case _Place.normal:
        final ext = extensionOf(name);
        if (_junkExts.contains(ext)) loose.add(item);
        if (ext == 'apk') apks.add(item);
    }
  }
  final cacheLimit = at.subtract(minCacheAge);
  final seen = <String>{};
  for (final dir in cacheDirs) {
    if (!Directory(dir).existsSync()) continue;
    for (final (path, st) in walkFiles(dir, report)) {
      // Um instalador extrai arquivos com a data original, de anos atrás: vale também a da criação.
      if (st.modified.isAfter(cacheLimit) || st.changed.isAfter(cacheLimit) || !seen.add(path)) continue;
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
    JunkGroup(JunkKind.thumbs, thumbs..sort(bySize)),
    JunkGroup(JunkKind.cache, cache..sort(bySize)),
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
