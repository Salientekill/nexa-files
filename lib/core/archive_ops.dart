import 'dart:io';

import 'package:archive/archive_io.dart';

import 'fs.dart';
import 'jobs.dart';

/// Rodam dentro de um [Job] (isolate), por isso usam as APIs síncronas.

class ZipEntryInfo {
  const ZipEntryInfo(this.name, this.size, this.isDir);
  final String name;
  final int size;
  final bool isDir;
}

List<ZipEntryInfo> listZip(String zipPath) {
  final input = InputFileStream(zipPath);
  try {
    final archive = ZipDecoder().decodeStream(input);
    return [for (final f in archive) ZipEntryInfo(f.name, f.size, f.isDirectory)];
  } finally {
    input.closeSync();
  }
}

/// Compacta [sources] em [zipPath]. Pastas entram com o próprio nome na raiz do ZIP.
String createZip(List<String> sources, String zipPath, Report report) {
  final encoder = ZipFileEncoder()..create(zipPath);
  var n = 0;
  try {
    for (final s in sources) {
      if (FileSystemEntity.isDirectorySync(s)) {
        encoder.addDirectorySync(Directory(s), followLinks: false);
      } else {
        encoder.addFileSync(File(s), baseName(s));
      }
      report(++n);
    }
  } finally {
    encoder.closeSync();
  }
  return zipPath;
}

/// Extrai em [destDir]. A biblioteca recusa entradas que apontam para fora do destino ("zip slip").
String extractZip(String zipPath, String destDir) {
  Directory(destDir).createSync(recursive: true);
  final input = InputFileStream(zipPath);
  try {
    extractArchiveToDiskSync(ZipDecoder().decodeStream(input), destDir);
  } finally {
    input.closeSync();
  }
  return destDir;
}
