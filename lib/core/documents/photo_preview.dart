import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// PSD com as camadas juntas, em PNG.
Uint8List psdPreview(Uint8List bytes) {
  if (bytes.length < 26) throw const FormatException('PSD incompleto');
  final head = ByteData.sublistView(bytes);
  if (head.getUint32(14) * head.getUint32(18) > 80000000) throw const FormatException('imagem grande demais');
  final photo = img.decodePsd(bytes);
  if (photo == null) throw const FormatException('PSD não reconhecido');
  const side = 4096;
  final wide = photo.width >= photo.height;
  final fit = max(photo.width, photo.height) <= side
      ? photo
      : img.copyResize(
          photo,
          width: wide ? side : null,
          height: wide ? null : side,
          interpolation: img.Interpolation.average,
        );
  return img.encodePng(fit, level: 1);
}

/// O JPEG que a câmera guarda dentro da foto RAW (CR2, NEF, ARW, DNG: todos TIFF por fora), e quantos quartos de volta
/// girar. Revelar o RAW de verdade exigiria um motor próprio para cada câmera.
Future<(Uint8List, int)> rawPreview(String path) async {
  final f = await File(path).open();
  try {
    final raw = _Raw(f, await f.length());
    final (found, orientation) = await raw.previews();
    for (final (at, size) in found) {
      final jpeg = Uint8List.sublistView(await raw.read(at, size));
      if (!_viewable(jpeg)) continue;
      // Com EXIF próprio, quem desenha a imagem já gira.
      return (jpeg, _hasExif(jpeg) ? 0 : const {3: 2, 6: 1, 8: 3}[orientation] ?? 0);
    }
    throw const FormatException('RAW sem prévia');
  } finally {
    await f.close();
  }
}

class _Raw {
  _Raw(this._file, this._total);
  final RandomAccessFile _file;
  final int _total;
  Endian _endian = Endian.little;

  // Compressão, posição e tamanho dos dados, orientação, sub-IFDs e o JPEG (posição e tamanho).
  static const _wanted = {0x103, 0x111, 0x112, 0x117, 0x14A, 0x201, 0x202};

  Future<ByteData> read(int at, int size) async {
    if (at < 0 || size < 0 || at + size > _total) throw const FormatException('RAW danificado');
    await _file.setPosition(at);
    return ByteData.sublistView(await _file.read(size));
  }

  /// Lugares que podem ter um JPEG, do maior para o menor, e a orientação da foto.
  Future<(List<(int, int)>, int)> previews() async {
    final head = await read(0, 8);
    _endian = head.getUint16(0) == 0x4949 ? Endian.little : Endian.big;
    if (head.getUint16(2, _endian) != 42) throw const FormatException('RAW não reconhecido');
    final pending = [head.getUint32(4, _endian)], seen = <int>{}, found = <(int, int)>[];
    var orientation = 1;
    while (pending.isNotEmpty && seen.length < 40) {
      final at = pending.removeAt(0);
      if (at == 0 || at + 2 > _total || !seen.add(at)) continue;
      final count = (await read(at, 2)).getUint16(0, _endian);
      if (at + 6 + count * 12 > _total) continue;
      final ifd = await read(at + 2, count * 12 + 4);
      final tags = await _tags(ifd, count);
      if (seen.length == 1) orientation = tags[0x112]?.first ?? 1;
      pending.addAll([...?tags[0x14A], ifd.getUint32(count * 12, _endian)]);
      void candidate(int offset, int length) {
        final o = tags[offset], l = tags[length];
        if (o == null || l == null || o.length != 1 || l.length != 1) return;
        if (l.first > 0 && l.first <= 64 << 20 && o.first + l.first <= _total) found.add((o.first, l.first));
      }

      candidate(0x201, 0x202);
      if (const [6, 7].contains(tags[0x103]?.first)) candidate(0x111, 0x117);
    }
    return (found..sort((a, b) => b.$2.compareTo(a.$2)), orientation);
  }

  Future<Map<int, List<int>>> _tags(ByteData ifd, int count) async {
    final out = <int, List<int>>{};
    for (var p = 0; p < count * 12; p += 12) {
      final tag = ifd.getUint16(p, _endian), short = ifd.getUint16(p + 2, _endian) == 3;
      final n = ifd.getUint32(p + 4, _endian), size = n * (short ? 2 : 4);
      if (!_wanted.contains(tag) || n == 0 || n > 64) continue;
      final inline = size <= 4;
      final data = inline ? ifd : await read(ifd.getUint32(p + 8, _endian), size);
      final base = inline ? p + 8 : 0;
      out[tag] = [
        for (var k = 0; k < n; k++)
          short ? data.getUint16(base + 2 * k, _endian) : data.getUint32(base + 4 * k, _endian),
      ];
    }
    return out;
  }
}

/// JPEG comum: os dados crus do sensor também vêm como JPEG, mas sem perdas (SOF3), que nada abre.
bool _viewable(Uint8List b) => _markers(b).any((m) => m.$1 == 0xC0 || m.$1 == 0xC1 || m.$1 == 0xC2);

bool _hasExif(Uint8List b) =>
    _markers(b).any((m) => m.$1 == 0xE1 && m.$2 + 4 <= b.length && String.fromCharCodes(b, m.$2, m.$2 + 4) == 'Exif');

/// Marcas do JPEG até a imagem em si: (código, início do conteúdo).
Iterable<(int, int)> _markers(Uint8List b) sync* {
  if (b.length < 4 || b[0] != 0xFF || b[1] != 0xD8) return;
  for (var i = 2; i + 4 <= b.length && b[i] == 0xFF;) {
    yield (b[i + 1], i + 4);
    if (b[i + 1] == 0xDA) return;
    i += 2 + (b[i + 2] << 8 | b[i + 3]);
  }
}
