import 'dart:io';

import 'package:archive/archive_io.dart';

import 'fs.dart';
import 'jobs.dart';
import '../l10n/l10n.dart';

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
  return p.endsWith('.zip') || p.endsWith('.cbz') || p.endsWith('.apk');
}

/// true se a entrada [name] foi escolhida em [only] (ela mesma ou uma pasta que a contém). null = tudo.
bool isEntrySelected(String name, Set<String>? only) {
  if (only == null) return true;
  var n = name.endsWith('/') ? name.substring(0, name.length - 1) : name;
  // Sobe pelas pastas do próprio caminho: O(profundidade) por entrada. Antes era O(itens escolhidos):
  // 2 mil escolhidos num compactado de 200 mil entradas = 400 milhões de comparações.
  while (true) {
    if (only.contains(n)) return true;
    final slash = n.lastIndexOf('/');
    if (slash < 0) return false;
    n = n.substring(0, slash);
  }
}

/// Conteúdo imediato da pasta [dir] ('' = raiz) de um compactado: pastas (inclusive as que só
/// aparecem no caminho dos arquivos) e arquivos, pastas primeiro e em ordem alfabética.
List<ZipEntryInfo> archiveChildren(List<ZipEntryInfo> entries, String dir) {
  final prefix = dir.isEmpty ? '' : '$dir/';
  final dirs = <String, int>{};
  final files = <ZipEntryInfo>[];
  for (final e in entries) {
    final name = e.name.contains(r'\') ? e.name.replaceAll(r'\', '/') : e.name;
    if (!name.startsWith(prefix)) continue;
    var rest = name.substring(prefix.length);
    while (rest.endsWith('/')) {
      rest = rest.substring(0, rest.length - 1);
    }
    if (rest.isEmpty) continue;
    final slash = rest.indexOf('/');
    if (slash >= 0 || e.isDir) {
      final sub = slash >= 0 ? rest.substring(0, slash) : rest;
      dirs[sub] = (dirs[sub] ?? 0) + (e.isDir ? 0 : e.size);
    } else {
      files.add(ZipEntryInfo(name, e.size, false));
    }
  }
  int byName(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());
  return [
    for (final d in (dirs.keys.toList()..sort(byName))) ZipEntryInfo('$prefix$d', dirs[d]!, true),
    ...files..sort((a, b) => byName(a.name, b.name)),
  ];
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
    // O decoder tolera lixo e devolve lista vazia; um ZIP vazio de verdade tem só o diretório final (22 bytes).
    if (archive.isEmpty && input.length > 22) throw FormatException(currentL10n.coreZipNoEntries);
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
/// [only]: extrai só essas entradas (e o que houver dentro das pastas escolhidas).
String extractZip(String zipPath, String destDir, {String? password, int? maxBytes, Set<String>? only}) {
  final input = InputFileStream(zipPath);
  final existed = Directory(destDir).existsSync();
  try {
    final all = ZipDecoder().decodeStream(input, password: password);
    final archive = only == null ? all : Archive();
    if (only != null) {
      for (final f in all) {
        if (isEntrySelected(f.name, only)) archive.addFile(f);
      }
    }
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
