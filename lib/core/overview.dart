import 'dart:math';
import 'dart:typed_data';

import 'analysis.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'index_isolate.dart';
import 'storage_index.dart';

// Cards "Todos os arquivos", "Criados recentemente" e "Pastas de apps" da Análise (como no ES),
// tudo consultado no índice, sem tocar no disco.

const recentCreatedDays = 7;

/// Um item de "Todos os arquivos": fatia do armazenamento usado e, nas pastas, quantos arquivos e
/// subpastas há dentro (recursivo).
class SizedEntry {
  const SizedEntry(this.item, this.share, {this.files = 0, this.dirs = 0, this.mainKind});
  final AnalysisItem item;
  final double share; // 0..1 de [whole] em [folderSizes]
  final int files, dirs;
  final FileKind? mainKind; // pasta: o tipo que mais ocupa dentro dela
}

/// Itens imediatos de [path], maiores primeiro, com a fatia de [whole] (o uso do volume, ou o
/// tamanho da raiz analisada). Só lê os totais já guardados nos nós: custa o número de filhos.
List<SizedEntry> folderSizes(StorageIndex idx, String path, {required int whole}) =>
    folderPage(idx, path, whole: whole, limit: 1 << 30).entries;

/// Uma página de [folderSizes]: total de itens, soma dos tamanhos e as [limit] entradas a partir de
/// [offset]. Roda no isolate do índice; a ordem fica em cache para as páginas seguintes.
typedef FolderChunk = ({int total, int bytes, List<SizedEntry> entries});

FolderChunk folderPage(
  StorageIndex idx,
  String path, {
  required int whole,
  int offset = 0,
  int limit = 500,
  ItemSort sort = ItemSort.largest,
}) {
  final node = idx.nodeAt(path);
  if (node == null) return (total: 0, bytes: 0, entries: const []);
  final nd = node.dirs.length;
  int sizeOf(int k) => k < nd ? node.dirs[k].size : node.files.sizes[k - nd];
  final order = cachedIn(idx, 'children:$path:${sort.name}', () {
    int date(int k) => k < nd ? node.dirs[k].newest : node.files.mtimes[k - nd];
    final count = nd + node.files.length;
    final names = sort != ItemSort.name
        ? const <String>[]
        : [for (var k = 0; k < count; k++) (k < nd ? node.dirs[k].name : node.files.name(k - nd)).toLowerCase()];
    return Int32List.fromList(
      List.generate(count, (k) => k)..sort(switch (sort) {
        ItemSort.largest => (a, b) => sizeOf(b).compareTo(sizeOf(a)),
        ItemSort.smallest => (a, b) => sizeOf(a).compareTo(sizeOf(b)),
        ItemSort.newest => (a, b) => date(b).compareTo(date(a)),
        ItemSort.oldest => (a, b) => date(a).compareTo(date(b)),
        ItemSort.name => (a, b) => names[a].compareTo(names[b]),
      }),
    );
  });
  double share(int size) => whole > 0 ? size / whole : 0;
  SizedEntry entry(int k) {
    if (k < nd) {
      final d = node.dirs[k];
      return SizedEntry(
        AnalysisItem(
          path: joinPath(path, d.name),
          size: d.size,
          isDir: true,
          count: d.fileCount,
          modified: DateTime.fromMillisecondsSinceEpoch(d.newest),
        ),
        share(d.size),
        files: d.fileCount,
        dirs: d.dirCount,
        mainKind: FileKind.values.reduce((a, b) => d.kindSizes[b.index] > d.kindSizes[a.index] ? b : a),
      );
    }
    final i = k - nd;
    return SizedEntry(
      AnalysisItem(
        path: joinPath(path, node.files.name(i)),
        size: node.files.sizes[i],
        modified: DateTime.fromMillisecondsSinceEpoch(node.files.mtimes[i]),
      ),
      share(node.files.sizes[i]),
    );
  }

  return (
    total: order.length,
    bytes: node.size,
    entries: [for (var j = offset; j < min(order.length, offset + limit); j++) entry(order[j])],
  );
}

/// Novos (ou alterados) nos últimos [days] dias: quantos, quanto ocupam e os mais novos para a prévia.
typedef RecentSummary = ({int count, int size, List<AnalysisItem> newest});

RecentSummary recentSummary(StorageIndex idx, String root, {int days = recentCreatedDays, DateTime? now}) {
  final all = idx.recent(root, days, now: now);
  return (count: all.length, size: all.totalBytes, newest: all.page(0, 3));
}

/// Pastas criadas por um app: `Android/{data,obb,media}/<pacote>` e pastas da raiz com o nome do app.
class AppFolder {
  const AppFolder(this.package, this.label, this.folders);
  final String package;
  final String label; // nome do app instalado, ou o pacote (app já removido)
  final List<AnalysisItem> folders; // maiores primeiro; count = arquivos dentro

  int get size => folders.fold(0, (s, f) => s + f.size);
  int get files => folders.fold(0, (s, f) => s + f.count);
}

/// Pastas padrão do sistema que coincidem com nomes de apps ("Download", "Música"…): nunca são de um app.
const _systemFolders = {
  'android', 'dcim', 'download', 'downloads', 'pictures', 'movies', 'music', 'documents', 'alarms', //
  'notifications', 'ringtones', 'podcasts', 'audiobooks', 'recordings', 'screenshots',
};

/// Agrupa por app as pastas de [root]; [apps] = pacote -> nome dos apps instalados. Maiores primeiro,
/// só as que têm arquivos.
List<AppFolder> appFolders(StorageIndex idx, String root, {Map<String, String> apps = const {}}) {
  final groups = <String, List<AnalysisItem>>{};
  void add(String pkg, String path, IndexDir d) {
    if (d.fileCount == 0) return;
    final item = AnalysisItem(path: path, size: d.size, isDir: true, count: d.fileCount, label: apps[pkg] ?? pkg);
    (groups[pkg] ??= []).add(item);
  }

  final android = joinPath(root, 'Android');
  for (final sub in const ['data', 'obb', 'media']) {
    final base = joinPath(android, sub);
    for (final c in idx.nodeAt(base)?.dirs ?? const <IndexDir>[]) {
      if (c.name.contains('.')) add(c.name, joinPath(base, c.name), c);
    }
  }
  final byLabel = {for (final MapEntry(key: pkg, value: label) in apps.entries) label.toLowerCase(): pkg};
  for (final c in idx.nodeAt(root)?.dirs ?? const <IndexDir>[]) {
    final name = c.name.toLowerCase();
    final pkg = byLabel[name];
    if (pkg != null && !_systemFolders.contains(name)) add(pkg, joinPath(root, c.name), c);
  }
  return [
    for (final MapEntry(key: pkg, value: folders) in groups.entries)
      AppFolder(pkg, apps[pkg] ?? pkg, folders..sort((a, b) => b.size.compareTo(a.size))),
  ]..sort((a, b) => b.size.compareTo(a.size));
}
