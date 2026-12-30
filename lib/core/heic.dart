import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'fs.dart';

/// Quem abre e grava a imagem é o Android: uma foto de 48 MP não caberia na memória duas vezes.
const _channel = MethodChannel('nexa/photos');

bool get heicSupported => Platform.isAndroid;
const heicExts = {'heic', 'heif'};

enum HeicQuality {
  best(97, 0),
  high(90, 0),
  small(76, 2560);

  const HeicQuality(this.quality, this.side);
  final int quality, side; // side 0: o tamanho original
}

/// Converte [path] em JPEG no arquivo [out], com a data, a câmera e o lugar que estavam na foto.
Future<void> heicToJpeg(String path, String out, HeicQuality q) async {
  final tmp = '$out.nexa-tmp';
  try {
    await _channel.invokeMethod<void>('jpeg', {'path': path, 'out': tmp, 'quality': q.quality, 'side': q.side});
    final modified = await File(path).lastModified();
    await Isolate.run(() {
      final tiff = heicExif(File(path).readAsBytesSync());
      if (tiff == null) return;
      final jpeg = File(tmp).readAsBytesSync();
      File(tmp).writeAsBytesSync(jpegWithExif(jpeg, tiff), flush: true);
    });
    await File(tmp).rename(out);
    await File(out).setLastModified(modified).catchError((_) {});
  } on Object {
    await File(tmp).delete().then<void>((_) {}, onError: (_) {});
    rethrow;
  }
}

/// O nome do JPEG ao lado do HEIC, sem trocar nenhum arquivo.
Future<String> jpegBeside(String heic, String dir) {
  final name = baseName(heic), dot = name.lastIndexOf('.');
  return uniquePath(dir, '${dot > 0 ? name.substring(0, dot) : name}.jpg');
}

const _maxSegment = 65533 - 6; // um bloco do JPEG tem até 64 KB

/// O bloco EXIF de um HEIC (o conteúdo TIFF), com a foto marcada como "em pé": o Android já a gira ao abrir. null se
/// não há, ou se é grande demais para um JPEG.
Uint8List? heicExif(Uint8List b) {
  for (final (at, size) in _exifItems(b)) {
    if (at < 0 || size < 14 || at + size > b.length) continue;
    // O item começa com 4 bytes: quanto pular até o TIFF (costuma haver "Exif\0\0" no meio).
    final skip = ByteData.sublistView(b).getUint32(at);
    final start = at + 4 + skip;
    if (skip > 64 || start + 8 > at + size) continue;
    final tiff = Uint8List.fromList(Uint8List.sublistView(b, start, at + size));
    if (!_upright(tiff) || tiff.length > _maxSegment) return null;
    return tiff;
  }
  return null;
}

/// (posição, tamanho) dos itens "Exif", pelas caixas iinf e iloc.
List<(int, int)> _exifItems(Uint8List b) {
  final d = ByteData.sublistView(b);
  String name(int at) => String.fromCharCodes(b, at, at + 4);
  Iterable<(String, int, int)> boxes(int from, int to) sync* {
    for (var i = from; i + 8 <= to;) {
      var size = d.getUint32(i), head = 8;
      if (size == 1 && i + 16 <= to) {
        size = d.getUint64(i + 8);
        head = 16;
      } else if (size == 0) {
        size = to - i;
      }
      if (size < head || i + size > to) return;
      yield (name(i + 4), i + head, i + size);
      i += size;
    }
  }

  try {
    final ids = <int>{}, out = <(int, int)>[];
    for (final (type, from, to) in boxes(0, b.length)) {
      if (type != 'meta') continue;
      final inside = boxes(from + 4, to).toList();
      for (final (t, f, end) in inside) {
        if (t != 'iinf') continue;
        for (final (t2, f2, _) in boxes(f + (b[f] == 0 ? 6 : 8), end)) {
          if (t2 != 'infe' || b[f2] < 2) continue;
          final wide = b[f2] > 2, id = wide ? d.getUint32(f2 + 4) : d.getUint16(f2 + 4);
          if (name(f2 + (wide ? 10 : 8)) == 'Exif') ids.add(id);
        }
      }
      for (final (t, f, _) in inside) {
        if (t != 'iloc') continue;
        final version = b[f], offsets = b[f + 4] >> 4, lengths = b[f + 4] & 15;
        final bases = b[f + 5] >> 4, indexes = version > 0 ? b[f + 5] & 15 : 0;
        var p = f + 6;
        int read(int n) {
          final v = switch (n) {
            0 => 0,
            2 => d.getUint16(p),
            4 => d.getUint32(p),
            8 => d.getUint64(p),
            _ => throw const FormatException('iloc'),
          };
          p += n;
          return v;
        }

        final count = read(version < 2 ? 2 : 4);
        for (var i = 0; i < count; i++) {
          final id = read(version < 2 ? 2 : 4), method = version > 0 ? read(2) & 15 : 0;
          read(2);
          final base = read(bases), extents = read(2);
          for (var e = 0; e < extents; e++) {
            read(indexes);
            final at = read(offsets), size = read(lengths);
            if (ids.contains(id) && method == 0 && extents == 1) out.add((base + at, size));
          }
        }
      }
    }
    return out;
  } on RangeError {
    return const []; // cortado ou fora do padrão: a foto sai sem os dados
  } on FormatException {
    return const [];
  }
}

/// Marca a orientação como normal, no lugar. false: não é um TIFF que dê para entender.
bool _upright(Uint8List t) {
  final e = switch ((t[0], t[1])) {
    (0x49, 0x49) => Endian.little,
    (0x4D, 0x4D) => Endian.big,
    _ => null,
  };
  if (e == null) return false;
  final d = ByteData.sublistView(t), at = d.getUint32(4, e);
  if (at + 2 > t.length) return false;
  final n = d.getUint16(at, e);
  if (at + 2 + n * 12 > t.length) return false;
  for (var i = 0; i < n; i++) {
    if (d.getUint16(at + 2 + i * 12, e) == 0x0112) d.setUint16(at + 2 + i * 12 + 8, 1, e);
  }
  return true;
}

/// [jpeg] com o bloco EXIF [tiff] logo no começo, no lugar do que houvesse.
Uint8List jpegWithExif(Uint8List jpeg, Uint8List tiff) {
  if (jpeg.length < 4 || jpeg[0] != 0xFF || jpeg[1] != 0xD8) throw const FormatException('JPEG');
  final size = tiff.length + 8,
      out = BytesBuilder(copy: false)
        ..add([0xFF, 0xD8, 0xFF, 0xE1, size >> 8, size & 255, 0x45, 0x78, 0x69, 0x66, 0, 0])
        ..add(tiff);
  for (var i = 2; i + 4 <= jpeg.length;) {
    final kind = jpeg[i + 1], end = min(jpeg.length, i + 2 + (jpeg[i + 2] << 8 | jpeg[i + 3]));
    if (jpeg[i] != 0xFF || kind == 0xDA) {
      out.add(Uint8List.sublistView(jpeg, i));
      break;
    }
    final exif = kind == 0xE1 && String.fromCharCodes(jpeg, i + 4, i + 8) == 'Exif';
    if (!exif) out.add(Uint8List.sublistView(jpeg, i, end));
    i = end;
  }
  return out.takeBytes();
}
