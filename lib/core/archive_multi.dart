import 'dart:io';
import 'dart:typed_data';

import 'package:koni_archive/io.dart';

import 'archive_ops.dart' show ZipEntryInfo, isEntrySelected;
import 'file_kinds.dart';
import 'fs.dart';
import 'jobs.dart';
import '../l10n/l10n.dart';

// 7z, RAR, TAR e GZIP via koni_archive (Dart puro, sem código nativo). O ZIP continua no
// archive_ops.dart (package:archive), já validado com 7-Zip incluindo AES.
// Rodam dentro de um Job (isolate): podem ser async.

/// Mídia e compactados já são comprimidos: guardar sem recomprimir no 7z é muito mais rápido
/// e o arquivo final fica praticamente do mesmo tamanho.
const _alreadyCompressed = {
  'jpg',
  'jpeg',
  'png',
  'webp',
  'heic',
  'gif',
  'mp4',
  'mkv',
  'webm',
  'mov',
  'avi',
  'mp3',
  'm4a',
  'aac',
  'ogg',
  'opus',
  'flac',
  'zip',
  '7z',
  'rar',
  'gz',
  'xz',
  'bz2',
  'apk',
  'apks',
  'pdf',
  'docx',
  'xlsx',
  'pptx',
  'epub',
};

Future<List<ZipEntryInfo>> listMulti(String path, {String? password}) async {
  final archive = await openArchiveFile(path, options: ArchiveReadOptions(password: password));
  try {
    return [
      for (final e in archive.entries)
        if (!e.pathEscapedRoot && (e.isFile || e.isDirectory)) ZipEntryInfo(e.path, e.uncompressedSize, e.isDirectory),
    ];
  } finally {
    await archive.close();
  }
}

/// Extrai em [destDir]. Entradas que tentam sair do destino ("../") ou links são ignoradas.
/// Em erro (senha errada, corrompido, cancelado), apaga a pasta criada e o arquivo pela metade.
/// Teto de itens por arquivo compactado (milhões de entradas vazias também travam o aparelho).
const maxArchiveEntries = 500000;

/// [maxBytes] limita o total extraído (contra "bombas" que explodem para dezenas de GB).
/// [only]: extrai só essas entradas (e o que houver dentro das pastas escolhidas).
Future<String> extractMulti(
  String path,
  String destDir,
  Report report, {
  String? password,
  int? maxBytes,
  Set<String>? only,
  int maxEntries = maxArchiveEntries,
}) async {
  final existed = Directory(destDir).existsSync();
  final archive = await openArchiveFile(path, options: ArchiveReadOptions(password: password));
  try {
    Directory(destDir).createSync(recursive: true);
    var n = 0, written = 0, total = 0;
    for (final e in archive.entries) {
      if (e.pathEscapedRoot || !(e.isFile || e.isDirectory) || !isEntrySelected(e.path, only)) continue;
      final target = e.path.split('/').where((p) => p.isNotEmpty).fold(destDir, joinPath);
      if (!isWithin(destDir, target) || target == destDir) continue;
      // Pastas contam: milhões de pastas vazias travam o aparelho tanto quanto milhões de arquivos.
      if (++written > maxEntries) throw FileSystemException(currentL10n.coreArchiveTooManyItems);
      if (e.isDirectory) {
        Directory(target).createSync(recursive: true);
        continue;
      }
      Directory(parentOf(target)).createSync(recursive: true);
      final out = File(target).openWrite();
      try {
        await out.addStream(
          archive.openRead(e).map((chunk) {
            total += chunk.length;
            if (maxBytes != null && total > maxBytes) {
              throw FileSystemException(currentL10n.coreArchiveNoSpace);
            }
            return chunk;
          }),
        );
        await out.close();
      } on Object {
        await out.close().catchError((_) {});
        if (File(target).existsSync()) File(target).deleteSync();
        rethrow;
      }
      final modified = e.modified;
      if (modified != null) {
        try {
          File(target).setLastModifiedSync(modified);
        } on FileSystemException {
          // Data é cosmética; alguns armazenamentos do Android não permitem mudar.
        }
      }
      report(++n);
    }
  } on Object catch (e) {
    if (!existed && Directory(destDir).existsSync()) Directory(destDir).deleteSync(recursive: true);
    // 7z não guarda verificador de senha: senha errada aparece como dado corrompido (CRC).
    final encrypted = archive.entries.any((x) => x.isEncrypted);
    if (encrypted && (e is ChecksumMismatchException || e is CorruptArchiveException)) {
      throw const FormatException('Wrong password for encrypted archive');
    }
    rethrow;
  } finally {
    await archive.close();
  }
  return destDir;
}

enum PackFormat {
  zip('ZIP', 'zip', true),
  sevenZ('7z', '7z', true),
  tar('TAR', 'tar', false);

  const PackFormat(this.label, this.ext, this.supportsPassword);
  final String label;
  final String ext;
  final bool supportsPassword;
}

/// Nível de compressão do ZIP (deflate). 7z e TAR não têm nível ajustável na biblioteca.
enum PackLevel {
  fast(1),
  normal(6),
  max(9);

  const PackLevel(this.deflate);
  final int deflate;
  String get label => switch (this) {
    fast => currentL10n.corePackLevelFast,
    normal => currentL10n.corePackLevelNormal,
    max => currentL10n.corePackLevelMax,
  };
}

/// Cria 7z ou TAR com [sources]; pastas entram com o próprio nome na raiz. 7z aceita senha (AES-256).
Future<String> createMulti(
  List<String> sources,
  String outPath,
  PackFormat format,
  Report report, {
  String? password,
}) async {
  final writer = await createArchiveFile(
    outPath,
    format: format == PackFormat.sevenZ ? const SevenZWriteFormat() : const TarWriteFormat(),
    options: ArchiveWriteOptions(password: password == null || password.isEmpty ? null : password),
  );
  var n = 0;
  Future<void> addFile(File f, String name) async {
    final size = f.lengthSync();
    final ext = extensionOf(name);
    await writer.addStream(
      ArchiveEntrySpec(
        path: name,
        modified: f.lastModifiedSync().toUtc(),
        compression: format == PackFormat.sevenZ && _alreadyCompressed.contains(ext) ? ArchiveCompression.stored : null,
      ),
      f.openRead().map((c) => c is Uint8List ? c : Uint8List.fromList(c)),
      size: size,
    );
    report(++n);
  }

  try {
    for (final s in sources) {
      final root = baseName(s);
      if (FileSystemEntity.isDirectorySync(s)) {
        await writer.addEntry(ArchiveEntrySpec(path: root, type: ArchiveEntryType.directory));
        for (final e in Directory(s).listSync(recursive: true, followLinks: false)) {
          final rel = '$root/${e.path.substring(s.length + 1).replaceAll('\\', '/')}';
          if (e is Directory) {
            await writer.addEntry(ArchiveEntrySpec(path: rel, type: ArchiveEntryType.directory));
          } else if (e is File && e.path != outPath) {
            // O próprio arquivo sendo criado pode estar dentro da pasta compactada: não se inclui.
            await addFile(e, rel);
          }
        }
      } else {
        await addFile(File(s), root);
      }
    }
  } catch (_) {
    await writer.close().catchError((_) {});
    await File(outPath).delete().catchError((_) => File(outPath)); // falhou/cancelou: sem arquivo quebrado
    rethrow;
  }
  await writer.close();
  return outPath;
}
