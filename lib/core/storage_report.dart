import 'dart:io';

import 'analysis.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'storage_index.dart';

/// Extensões de temporários, logs e downloads interrompidos. Cópias de segurança (.bak, .old) ficam de fora: alguém as
/// guardou de propósito.
const redundantExts = {'tmp', 'temp', 'log', 'dmp', ..._partialExts};
const _partialExts = {'crdownload', 'part', 'partial'};

/// Temporários, logs, downloads abandonados, arquivos vazios e pastas vazias sob [path], maiores primeiro. Sai só do
/// índice: antes de apagar, confira com [stillRedundant].
List<AnalysisItem> redundantFiles(StorageIndex index, String path) {
  final start = index.nodeAt(path);
  if (start == null) return const [];
  final partialLimit = DateTime.now().subtract(const Duration(days: partialDownloadDays)).millisecondsSinceEpoch;
  final apps = joinPath(path, 'Android'); // dados internos de apps
  final out = <AnalysisItem>[];

  bool redundant(DirFiles f, int i, String name) {
    if (name.startsWith('.') || devFolderNames.contains(name.toLowerCase())) return false; // marcadores de apps/galeria
    final ext = extensionOf(name);
    if (_partialExts.contains(ext)) return f.mtimes[i] < partialLimit; // ainda pode estar baixando
    return f.sizes[i] == 0 || redundantExts.contains(ext);
  }

  void visit(IndexDir d, String dir) {
    if (d.files.length == 0 && d.dirs.isEmpty && !d.hasUnlisted && !identical(d, start) && !d.name.startsWith('.')) {
      out.add(AnalysisItem(path: dir, size: 0, isDir: true));
    }
    for (var i = 0; i < d.files.length; i++) {
      final name = d.files.name(i);
      if (!redundant(d.files, i, name)) continue;
      final at = DateTime.fromMillisecondsSinceEpoch(d.files.mtimes[i]);
      out.add(AnalysisItem(path: joinPath(dir, name), size: d.files.sizes[i], modified: at));
    }
    for (final c in d.dirs) {
      final cp = joinPath(dir, c.name);
      if (c.name != '.thumbnails' && !devFolderNames.contains(c.name.toLowerCase()) && cp != apps) visit(c, cp);
    }
  }

  if (!isInDevFolder(path)) visit(start, path);
  return out..sort((a, b) => b.size.compareTo(a.size));
}

/// A análise pode ter minutos: o que estava vazio ainda está?
bool stillRedundant(AnalysisItem i) {
  if (i.size > 0) return true;
  try {
    return i.isDir ? Directory(i.path).listSync(followLinks: false).isEmpty : File(i.path).lengthSync() == 0;
  } on FileSystemException {
    return false;
  }
}
