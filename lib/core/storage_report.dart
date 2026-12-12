import 'analysis.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'storage_index.dart';

// Painel "Análise completa" (como o ES): tudo o que os cartões mostram sai do índice de armazenamento.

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

bool _isRedundant(String name, int size) {
  if (name == '.nomedia' || name.startsWith('.')) return false; // marcadores de apps/galeria
  return size == 0 || redundantExts.contains(extensionOf(name));
}

/// Relatório de [path] calculado só a partir do índice (nenhum acesso ao disco).
StorageReport reportFromIndex(StorageIndex index, String path, {DateTime? now}) {
  final start = index.nodeAt(path);
  final at = now ?? DateTime.now();
  final recentLimit = at.subtract(const Duration(days: recentDays)).millisecondsSinceEpoch;
  final sizeByKind = <FileKind, int>{}, countByKind = <FileKind, int>{};
  final redundant = <AnalysisItem>[];
  var recentCount = 0, recentSize = 0, largeCount = 0, largeSize = 0, thumbs = 0;
  final apps = joinPath(path, 'Android');

  void visit(IndexDir d, String dir, {required bool inThumbs, required bool inDev}) {
    final inApps = isWithin(apps, dir); // dados internos de apps: só contam no total
    if (d.files.length == 0 && d.dirs.isEmpty && !d.hasUnlisted && !identical(d, start) && !inApps) {
      if (!d.name.startsWith('.')) redundant.add(AnalysisItem(path: dir, size: 0, isDir: true));
    }
    for (var i = 0; i < d.files.length; i++) {
      final size = d.files.sizes[i], name = d.files.name(i);
      final kind = FileKind.values[d.files.kinds[i]];
      countByKind[kind] = (countByKind[kind] ?? 0) + 1;
      if (d.files.mtimes[i] > recentLimit) {
        recentCount++;
        recentSize += size;
      }
      if (size >= largeMinBytes) {
        largeCount++;
        largeSize += size;
      }
      if (inThumbs || name == '.thumbnails') {
        thumbs += size;
      } else if (!inApps && !inDev && !devFolderNames.contains(name.toLowerCase()) && _isRedundant(name, size)) {
        final p = joinPath(dir, name);
        redundant.add(
          AnalysisItem(path: p, size: size, modified: DateTime.fromMillisecondsSinceEpoch(d.files.mtimes[i])),
        );
      }
    }
    for (final c in d.dirs) {
      visit(
        c,
        joinPath(dir, c.name),
        inThumbs: inThumbs || c.name == '.thumbnails',
        inDev: inDev || devFolderNames.contains(c.name.toLowerCase()),
      );
    }
  }

  if (start != null) visit(start, path, inThumbs: false, inDev: isInDevFolder(path));
  for (final k in FileKind.values) {
    final s = start?.kindSizes[k.index] ?? 0;
    if (countByKind.containsKey(k)) sizeByKind[k] = s;
  }
  final top = [
    for (final c in start?.dirs ?? const <IndexDir>[])
      if (c.fileCount > 0) AnalysisItem(path: joinPath(path, c.name), size: c.size, isDir: true),
  ]..sort((a, b) => b.size.compareTo(a.size));
  redundant.sort((a, b) => b.size.compareTo(a.size));
  return StorageReport(
    files: start?.fileCount ?? 0,
    size: start?.size ?? 0,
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
