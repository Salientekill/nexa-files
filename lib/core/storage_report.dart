import 'dart:io';

import 'analysis.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'jobs.dart';

// Painel "Análise completa" (como o ES): uma única varredura calcula tudo o que os cartões mostram.
// Roda num isolate (ver [Job]); por isso I/O síncrono.

const recentDays = 7;
const largeMinBytes = 50 * 1024 * 1024;

/// Extensões de arquivos que sobram de downloads interrompidos, logs e cópias de segurança.
const redundantExts = {'tmp', 'temp', 'log', 'bak', 'old', 'dmp', 'chk', 'crdownload', 'part', 'partial'};

class StorageReport {
  const StorageReport({
    required this.files,
    required this.size,
    required this.sizeByKind,
    required this.countByKind,
    required this.recentCount,
    required this.recentSize,
    required this.largeCount,
    required this.largeSize,
    required this.thumbsSize,
    required this.redundant,
    required this.topFolders,
  });

  final int files, size;
  final Map<FileKind, int> sizeByKind, countByKind;
  final int recentCount, recentSize, largeCount, largeSize;
  final int thumbsSize; // miniaturas em cache (.thumbnails), recriáveis
  final List<AnalysisItem> redundant; // .tmp/.log/vazios e pastas vazias
  final List<AnalysisItem> topFolders; // pastas do primeiro nível, maiores primeiro

  int get redundantSize => redundant.fold(0, (s, i) => s + i.size);
}

bool _isRedundant(String path, int size) {
  final name = baseName(path);
  if (name == '.nomedia' || name.startsWith('.')) return false; // marcadores de apps/galeria
  return size == 0 || redundantExts.contains(extensionOf(path));
}

StorageReport buildStorageReport(String root, Report report, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final recentLimit = at.subtract(const Duration(days: recentDays));
  final sizeByKind = <FileKind, int>{}, countByKind = <FileKind, int>{};
  final topSize = <String, int>{};
  final redundant = <AnalysisItem>[];
  var files = 0, size = 0, recentCount = 0, recentSize = 0, largeCount = 0, largeSize = 0, thumbs = 0;
  var seen = 0;
  final stack = [root];
  while (stack.isNotEmpty) {
    final dir = stack.removeLast();
    List<FileSystemEntity> list;
    try {
      list = Directory(dir).listSync(followLinks: false);
    } on FileSystemException {
      continue;
    }
    final inApps = isWithin(joinPath(root, 'Android'), dir); // dados internos de apps: só contam no total
    if (list.isEmpty && dir != root && !inApps && !baseName(dir).startsWith('.')) {
      redundant.add(AnalysisItem(path: dir, size: 0, isDir: true));
    }
    for (final e in list) {
      if (e is Directory) {
        if (!skipDirNames.contains(baseName(e.path))) stack.add(e.path);
        continue;
      }
      if (e is! File) continue;
      FileStat st;
      try {
        st = e.statSync();
      } on FileSystemException {
        continue;
      }
      report(++seen);
      final path = e.path;
      files++;
      size += st.size;
      final kind = FileKind.of(path);
      sizeByKind[kind] = (sizeByKind[kind] ?? 0) + st.size;
      countByKind[kind] = (countByKind[kind] ?? 0) + 1;
      if (st.modified.isAfter(recentLimit)) {
        recentCount++;
        recentSize += st.size;
      }
      if (st.size >= largeMinBytes) {
        largeCount++;
        largeSize += st.size;
      }
      final rel = path.substring(root.length).split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty).toList();
      if (rel.length > 1) topSize[rel.first] = (topSize[rel.first] ?? 0) + st.size;
      if (rel.contains('.thumbnails')) {
        thumbs += st.size;
      } else if (!inApps && !isInDevFolder(path) && _isRedundant(path, st.size)) {
        redundant.add(AnalysisItem(path: path, size: st.size, modified: st.modified));
      }
    }
  }
  final top = [
    for (final e in topSize.entries) AnalysisItem(path: joinPath(root, e.key), size: e.value, isDir: true),
  ]..sort((a, b) => b.size.compareTo(a.size));
  redundant.sort((a, b) => b.size.compareTo(a.size));
  return StorageReport(
    files: files,
    size: size,
    sizeByKind: sizeByKind,
    countByKind: countByKind,
    recentCount: recentCount,
    recentSize: recentSize,
    largeCount: largeCount,
    largeSize: largeSize,
    thumbsSize: thumbs,
    redundant: redundant,
    topFolders: top,
  );
}
