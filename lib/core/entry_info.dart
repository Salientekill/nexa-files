import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fvp/mdk.dart' as mdk;
import 'package:image/image.dart' as img;

// Dados extras da tela "Detalhes": permissões, EXIF de fotos e informações de mídia.

/// Se o app consegue ler/gravar [path]. Arquivo: tenta abrir de verdade (no Android o modo Unix do
/// armazenamento compartilhado não diz o que o app pode fazer). Pasta: lê a listagem; gravação pelo
/// bit de escrita do dono (criar algo só para testar mudaria a pasta).
Future<({bool read, bool write})> probeAccess(String path, {required bool isDir, required FileStat stat}) async {
  Future<bool> attempt(Future<void> Function() f) async {
    try {
      await f();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  if (isDir) {
    final read = await attempt(() => Directory(path).list().take(1).drain<void>());
    return (read: read, write: stat.mode & 0x80 != 0);
  }
  final read = await attempt(() async => (await File(path).open()).close());
  // append não altera o conteúdo nem a data de modificação enquanto nada é escrito.
  final write = await attempt(() async => (await File(path).open(mode: FileMode.append)).close());
  return (read: read, write: write);
}

typedef ExifSummary = ({String? taken, String? make, String? model, double? lat, double? lon});

const _exifHeaderBytes = 128 * 1024; // o bloco APP1 (EXIF) tem no máximo 64 KB e fica no começo do JPEG

/// EXIF lido só do começo do JPEG. null se não houver nada útil.
Future<ExifSummary?> readExif(String path) async {
  final raf = await File(path).open();
  final Uint8List head;
  try {
    head = await raf.read(_exifHeaderBytes);
  } finally {
    await raf.close();
  }
  return exifSummary(head);
}

ExifSummary? exifSummary(Uint8List jpegHead) {
  final exif = img.decodeJpgExif(jpegHead);
  if (exif == null) return null;
  String? text(img.IfdValue? v) {
    final s = v?.toString().replaceAll('\x00', '').trim();
    return s == null || s.isEmpty ? null : s;
  }

  final taken = text(exif.exifIfd[0x9003]) ?? text(exif.imageIfd[0x0132]); // DateTimeOriginal, DateTime
  final gps = exif.gpsIfd;
  double? coord(int valueTag, int refTag) {
    final v = gps[valueTag];
    if (v == null || v.length < 3) return null;
    final deg = v.toDouble(0) + v.toDouble(1) / 60 + v.toDouble(2) / 3600;
    if (deg.isNaN || deg.isInfinite) return null;
    final ref = (text(gps[refTag]) ?? '').toUpperCase();
    return ref.startsWith('S') || ref.startsWith('W') ? -deg : deg;
  }

  final r = (
    taken: formatExifDate(taken),
    make: text(exif.imageIfd[0x010f]),
    model: text(exif.imageIfd[0x0110]),
    lat: coord(0x0002, 0x0001),
    lon: coord(0x0004, 0x0003),
  );
  return r.taken == null && r.make == null && r.model == null && r.lat == null ? null : r;
}

/// "2024:05:01 12:34:56" -> "01/05/2024 12:34". Formato desconhecido volta como veio.
String? formatExifDate(String? raw) {
  if (raw == null) return null;
  final m = RegExp(r'^(\d{4}):(\d{2}):(\d{2})[ T](\d{2}):(\d{2})').firstMatch(raw);
  if (m == null) return raw;
  return '${m[3]}/${m[2]}/${m[1]} ${m[4]}:${m[5]}';
}

/// Largura x altura sem decodificar os pixels (o codec do sistema lê só o cabeçalho).
Future<(int, int)?> imageSize(String path) async {
  ui.ImmutableBuffer? buffer;
  ui.ImageDescriptor? descriptor;
  try {
    buffer = await ui.ImmutableBuffer.fromFilePath(path);
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    return (descriptor.width, descriptor.height);
  } on Object {
    return null; // formato que o sistema não abre (PSD, RAW, SVG…)
  } finally {
    descriptor?.dispose();
    buffer?.dispose();
  }
}

typedef MediaSummary = ({Duration duration, int width, int height, String? videoCodec, String? audioCodec});

/// Duração, resolução e codecs pelo libmdk (o mesmo motor do player), sem abrir tela nem tocar.
Future<MediaSummary?> readMediaInfo(String path) async {
  final player = mdk.Player();
  try {
    player.media = path;
    await player.prepare().timeout(const Duration(seconds: 6));
    final info = player.mediaInfo;
    if (info.streams == 0) return null;
    final video = info.video?.firstOrNull?.codec;
    final audio = info.audio?.firstOrNull?.codec;
    String? name(String? c) => c == null || c.isEmpty ? null : c.toUpperCase();
    return (
      duration: Duration(milliseconds: info.duration),
      width: video?.width ?? 0,
      height: video?.height ?? 0,
      videoCodec: name(video?.codec),
      audioCodec: name(audio?.codec),
    );
  } on Object {
    return null;
  } finally {
    unawaited(player.disposeAsync());
  }
}
