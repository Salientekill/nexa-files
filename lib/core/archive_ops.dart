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

/// true se o erro vindo de um Job é "compactado protegido / senha errada" (ZIP, 7z ou RAR).
bool isPasswordError(Object e) {
  final t = '$e'.toLowerCase();
  return t.contains('password') || t.contains('encrypted');
}

/// Extensões que o app abre como compactado (as duplas como .tar.gz vêm primeiro).
const archiveSuffixes = [
  '.tar.gz',
  '.tar.bz2',
  '.tar.xz',
  '.zip',
  '.7z',
  '.rar',
  '.tar',
  '.tgz',
  '.gz',
  '.cbz',
  '.cb7',
  '.cbr',
  '.cbt',
];

bool isArchivePath(String path) => archiveSuffixes.any(path.toLowerCase().endsWith);

bool isZipPath(String path) {
  final p = path.toLowerCase();
  return p.endsWith('.zip') || p.endsWith('.cbz');
}

/// "fotos.tar.gz" -> "fotos" (nome da pasta ao extrair).
String archiveStem(String name) {
  final lower = name.toLowerCase();
  for (final s in archiveSuffixes) {
    if (lower.endsWith(s) && name.length > s.length) return name.substring(0, name.length - s.length);
  }
  return name;
}

List<ZipEntryInfo> listZip(String zipPath, {String? password}) {
  final input = InputFileStream(zipPath);
  try {
    final archive = ZipDecoder().decodeStream(input, password: password);
    return [for (final f in archive) ZipEntryInfo(f.name, f.size, f.isDirectory)];
  } finally {
    input.closeSync();
  }
}

/// Compacta [sources] em [zipPath]. Pastas entram com o próprio nome na raiz do ZIP.
/// Com [password], usa AES (padrão WinZip; abre no 7-Zip, WinRAR e no próprio Nexa Files).
/// [level]: deflate 1 (rápida) a 9 (máxima); 6 é o padrão do ZIP.
String createZip(List<String> sources, String zipPath, Report report, {String? password, int level = 6}) {
  final encoder = ZipFileEncoder(password: password == null || password.isEmpty ? null : password)
    ..create(zipPath, level: level);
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
/// [maxBytes] limita o total extraído (contra "bombas" que explodem para dezenas de GB).
String extractZip(String zipPath, String destDir, {String? password, int? maxBytes}) {
  final input = InputFileStream(zipPath);
  final existed = Directory(destDir).existsSync();
  try {
    final archive = ZipDecoder().decodeStream(input, password: password);
    Directory(destDir).createSync(recursive: true);
    extractArchiveToDiskSync(archive, destDir, throwOnError: true, maxSize: maxBytes);
  } catch (_) {
    // A senha só é conferida durante a extração: não deixa para trás uma pasta pela metade.
    if (!existed && Directory(destDir).existsSync()) Directory(destDir).deleteSync(recursive: true);
    rethrow;
  } finally {
    input.closeSync();
  }
  return destDir;
}
