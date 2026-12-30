import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'file_kinds.dart';
import 'fs.dart';
import 'platform_bridge.dart';

// O lugar onde a foto foi tirada fica em até três blocos do arquivo: EXIF (GPS), XMP e, na "foto com movimento", o
// vídeo embutido. Aqui eles são apagados no lugar, sem mudar o tamanho do arquivo nem tocar na imagem. Serve para
// qualquer formato que carregue esses blocos (JPEG, HEIC, WebP, PNG, DNG).

const _locatedExts = {'jpg', 'jpeg', 'heic', 'heif', 'avif', 'webp', 'png', 'dng', 'tif', 'tiff'};

/// No JPEG o começo basta para saber se há localização: o EXIF vem antes da imagem. Nos outros formatos ele pode vir
/// depois (no WebP é a regra; TIFF, PNG e HEIC permitem), e só o arquivo inteiro responde.
const _headBytes = 1024 * 1024;

/// As fotos de [paths] que dizem onde foram tiradas.
Future<Set<String>> photosWithLocation(List<String> paths) {
  final photos = [
    for (final p in paths)
      if (_locatedExts.contains(extensionOf(p))) p,
  ];
  if (photos.isEmpty) return Future.value(const {});
  return Isolate.run(() {
    final out = <String>{};
    for (final p in photos) {
      try {
        final raf = File(p).openSync();
        try {
          final head = raf.readSync(_headBytes);
          final jpeg = head.length > 1 && head[0] == 0xFF && head[1] == 0xD8; // pelo conteúdo: o nome pode mentir
          if (hasLocation(head)) {
            out.add(p);
          } else if (!jpeg && raf.lengthSync() > head.length) {
            raf.setPositionSync(0);
            if (hasLocation(raf.readSync(raf.lengthSync()))) out.add(p);
          }
        } finally {
          raf.closeSync();
        }
      } on FileSystemException {
        // pasta com nome de foto, ou sumiu: quem envia dirá
      }
    }
    return out;
  });
}

/// Onde ficam as cópias sem localização. As do cofre ([private]) saem quando ele tranca.
Future<Directory> locationTempDir({bool private = false}) async =>
    Directory(joinPath((await appTempDir()).path, private ? 'sem-local-cofre' : 'sem-local'));

/// Cópias de [photos] sem a localização, com o mesmo nome. Caminho original → cópia.
Future<Map<String, String>> copiesWithoutLocation(Iterable<String> photos, {bool private = false}) async {
  final root = await locationTempDir(private: private);
  final list = [...photos], run = '${DateTime.now().microsecondsSinceEpoch}';
  return Isolate.run(() {
    root.createSync(recursive: true);
    // Outro envio pode ainda estar lendo as de agora há pouco: só saem as de ontem.
    for (final old in root.listSync()) {
      if (DateTime.now().difference(old.statSync().modified) > const Duration(days: 1)) {
        old.deleteSync(recursive: true);
      }
    }
    final out = <String, String>{};
    for (final (i, p) in list.indexed) {
      final bytes = File(p).readAsBytesSync();
      eraseLocation(bytes);
      // Uma pasta para cada: fotos de lugares diferentes podem ter o mesmo nome.
      final dir = Directory(joinPath(joinPath(root.path, run), '$i'))..createSync(recursive: true);
      final copy = File(joinPath(dir.path, baseName(p)))..writeAsBytesSync(bytes);
      try {
        copy.setLastModifiedSync(File(p).lastModifiedSync());
      } on FileSystemException {
        // a data é cosmética
      }
      out[p] = copy.path;
    }
    return out;
  });
}

/// Tira a localização (ou, com [everything], todos os dados) da própria foto. A data do arquivo fica.
Future<void> cleanPhoto(String path, {bool everything = false}) async {
  final file = File(path), modified = await file.lastModified();
  final bytes = await Isolate.run(() {
    final b = file.readAsBytesSync();
    if (everything) return withoutMetadata(b) ?? (throw const FormatException('JPEG'));
    eraseLocation(b);
    return b;
  });
  await writeAtomic(path, bytes);
  await file.setLastModified(modified).catchError((_) {});
}

/// "Remover todos os dados" refaz o arquivo sem os blocos; só para os formatos em que isso é simples e seguro.
bool canCleanEverything(String path) => const {'jpg', 'jpeg', 'png'}.contains(extensionOf(path));

bool hasLocation(Uint8List b) => _scan(b, erase: false);

/// Apaga a localização em [b], no lugar. Diz se havia alguma.
bool eraseLocation(Uint8List b) {
  final found = _scan(b, erase: true);
  if (found) _fixPng(b);
  return found;
}

/// Percorre [b] uma vez procurando os três blocos.
bool _scan(Uint8List b, {required bool erase}) {
  var found = false;
  for (var i = 0; i + 8 < b.length; i++) {
    final c = b[i];
    final hit = switch (c) {
      0x49 when b[i + 1] == 0x49 && b[i + 2] == 0x2A && b[i + 3] == 0 => _tiff(b, i, Endian.little, erase),
      0x4D when b[i + 1] == 0x4D && b[i + 2] == 0 && b[i + 3] == 0x2A => _tiff(b, i, Endian.big, erase),
      0x65 when _at(b, i, 'exif:GPS') => _xmp(b, i, erase),
      0xA9 when b[i + 1] == 0x78 && b[i + 2] == 0x79 && b[i + 3] == 0x7A => _video(b, i, erase),
      _ => false,
    };
    if (!hit) continue;
    if (!erase) return true;
    found = true;
  }
  return found;
}

bool _at(Uint8List b, int i, String s) {
  if (i < 0 || i + s.length > b.length) return false;
  for (var k = 0; k < s.length; k++) {
    if (b[i + k] != s.codeUnitAt(k)) return false;
  }
  return true;
}

const _typeSizes = [0, 1, 1, 2, 4, 8, 1, 1, 2, 4, 8, 4, 8, 4];

/// O bloco EXIF que começa em [start]. O GPS só conta se tiver latitude ou longitude de verdade: câmeras com a
/// localização desligada às vezes deixam um bloco vazio.
bool _tiff(Uint8List b, int start, Endian e, bool erase) {
  final d = ByteData.sublistView(b);
  final ifd = _directory(d, start, d.getUint32(start + 4, e), e);
  if (ifd == null) return false;
  final (first, count) = ifd;
  for (var n = 0; n < count; n++) {
    final entry = first + n * 12;
    if (d.getUint16(entry, e) != 0x8825) continue;
    final gps = _directory(d, start, d.getUint32(entry + 8, e), e);
    if (gps == null) return false;
    final (gpsFirst, gpsCount) = gps;
    var located = false;
    final values = <(int, int)>[];
    for (var g = 0; g < gpsCount; g++) {
      final at = gpsFirst + g * 12, tag = d.getUint16(at, e), type = d.getUint16(at + 2, e);
      final size = (type < _typeSizes.length ? _typeSizes[type] : 0) * d.getUint32(at + 4, e);
      if (size <= 4 || size > 4096) continue; // cabe na própria linha, ou não é um valor de GPS
      final value = start + d.getUint32(at + 8, e);
      if (value + size > b.length) continue;
      values.add((value, size));
      if ((tag == 2 || tag == 4) && b.getRange(value, value + size).any((x) => x != 0)) located = true;
    }
    if (!located) return false;
    if (!erase) return true;
    for (final (at, size) in values) {
      b.fillRange(at, at + size, 0);
    }
    b.fillRange(gpsFirst - 2, gpsFirst + gpsCount * 12, 0);
    // Tira a linha que apontava para o GPS, puxando as de baixo.
    final end = first + count * 12 + 4;
    b
      ..setRange(entry, end - 12, Uint8List.fromList(b.sublist(entry + 12, end)))
      ..fillRange(end - 12, end, 0);
    d.setUint16(first - 2, count - 1, e);
    return true;
  }
  return false;
}

/// (primeira linha, quantas) da lista em [offset], se couber no arquivo e fizer sentido.
(int, int)? _directory(ByteData d, int start, int offset, Endian e) {
  final at = start + offset;
  if (offset < 8 || at + 2 > d.lengthInBytes) return null;
  final count = d.getUint16(at, e);
  if (count == 0 || count > 512 || at + 2 + count * 12 + 4 > d.lengthInBytes) return null;
  return (at + 2, count);
}

/// Como atributo (exif:GPSLatitude="…") ou elemento (`<exif:GPSLatitude>`), no texto do XMP. Vira espaço em branco.
bool _xmp(Uint8List b, int i, bool erase) {
  var name = i + 8;
  while (name < b.length && (b[name] | 32) >= 0x61 && (b[name] | 32) <= 0x7A) {
    name++;
  }
  final tag = String.fromCharCodes(b, i, name), limit = min(b.length, name + 2048);
  var from = i, to = -1;
  if (i > 0 && b[i - 1] == 0x3C) {
    from = i - 1;
    final close = '</$tag>';
    for (var k = name; k < limit; k++) {
      if (_at(b, k, close)) {
        to = k + close.length;
        break;
      }
    }
  } else if (name + 1 < b.length && b[name] == 0x3D && (b[name + 1] == 0x22 || b[name + 1] == 0x27)) {
    final k = b.indexOf(b[name + 1], name + 2);
    if (k >= 0 && k < limit) to = k + 1;
  }
  if (to < 0) return false;
  if (erase) b.fillRange(from, to, 0x20);
  // Versão ou precisão sozinhas não dizem onde foi.
  return erase || tag == 'exif:GPSLatitude' || tag == 'exif:GPSLongitude';
}

/// "©xyz" do vídeo embutido: vira uma caixa "free", que os leitores pulam.
bool _video(Uint8List b, int i, bool erase) {
  if (i < 4 || i + 9 > b.length) return false;
  final size = ByteData.sublistView(b).getUint32(i - 4);
  if (size < 16 || size > 512 || i - 4 + size > b.length) return false;
  if (b[i + 8] != 0x2B && b[i + 8] != 0x2D) return false; // "+12.34-056.78/"
  if (erase) {
    b
      ..setAll(i, 'free'.codeUnits)
      ..fillRange(i + 4, i - 4 + size, 0);
  }
  return true;
}

const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

bool _isPng(Uint8List b) => b.length > 8 && [for (var i = 0; i < 8; i++) b[i] == _pngSignature[i]].every((x) => x);

/// Os pedaços de um PNG: (começo, fim, tipo).
Iterable<(int, int, String)> _chunks(Uint8List b) sync* {
  final d = ByteData.sublistView(b);
  for (var i = 8; i + 12 <= b.length;) {
    final end = i + 12 + d.getUint32(i);
    if (end > b.length) return;
    yield (i, end, String.fromCharCodes(b, i + 4, i + 8));
    i = end;
  }
}

/// No PNG cada pedaço tem uma soma de verificação: refaz a dos que podem ter mudado.
void _fixPng(Uint8List b) {
  if (!_isPng(b)) return;
  final d = ByteData.sublistView(b);
  for (final (at, end, type) in _chunks(b)) {
    if (const {'eXIf', 'iTXt', 'tEXt'}.contains(type)) d.setUint32(end - 4, _crc(b, at + 4, end - 4));
  }
}

int _crc(Uint8List b, int from, int to) {
  var c = 0xFFFFFFFF;
  for (var i = from; i < to; i++) {
    c ^= b[i];
    for (var k = 0; k < 8; k++) {
      c = c & 1 == 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}

/// A foto só com a imagem, as cores e a orientação. null se não for um JPEG ou PNG que dê para entender.
Uint8List? withoutMetadata(Uint8List b) {
  final out = BytesBuilder(copy: false);
  if (_isPng(b)) {
    out.add(_pngSignature);
    var ended = false;
    for (final (at, end, type) in _chunks(b)) {
      if (!const {'eXIf', 'iTXt', 'tEXt', 'zTXt', 'tIME'}.contains(type)) out.add(Uint8List.sublistView(b, at, end));
      ended = type == 'IEND';
      if (ended) break;
    }
    return ended ? out.takeBytes() : null;
  }
  if (b.length < 4 || b[0] != 0xFF || b[1] != 0xD8) return null;
  final turned = _orientation(b);
  out.add(const [0xFF, 0xD8]);
  if (turned > 1) {
    out.add([
      0xFF, 0xE1, 0, 34, 0x45, 0x78, 0x69, 0x66, 0, 0, // "Exif"
      0x4D, 0x4D, 0, 0x2A, 0, 0, 0, 8, 0, 1, 1, 0x12, 0, 3, 0, 0, 0, 1, 0, turned, 0, 0, 0, 0, 0, 0, //
    ]);
  }
  for (var i = 2; i + 4 <= b.length && b[i] == 0xFF;) {
    final kind = b[i + 1];
    if (kind == 0xDA) {
      // Da imagem até o fim dela: o que vier depois (vídeo, mapa de brilho) fica de fora.
      for (var k = i + 2; k + 1 < b.length; k++) {
        if (b[k] != 0xFF || b[k + 1] != 0xD9) continue;
        out.add(Uint8List.sublistView(b, i, k + 2));
        return out.takeBytes();
      }
      return null;
    }
    final end = i + 2 + (b[i + 2] << 8 | b[i + 3]);
    if (end > b.length) return null;
    final keep = switch (kind) {
      0xE0 || 0xEE => true, // JFIF e Adobe: dizem como ler as cores
      0xE2 => _at(b, i + 4, 'ICC_PROFILE'),
      >= 0xE1 && <= 0xEF || 0xFE => false,
      _ => true,
    };
    if (keep) out.add(Uint8List.sublistView(b, i, end));
    i = end;
  }
  return null;
}

int _orientation(Uint8List b) {
  final d = ByteData.sublistView(b);
  for (var i = 2; i + 10 < min(b.length, _headBytes); i++) {
    if (!_at(b, i, 'Exif\x00\x00')) continue;
    final start = i + 6, e = b[start] == 0x49 ? Endian.little : Endian.big;
    if (start + 8 > b.length) return 1;
    if (_directory(d, start, d.getUint32(start + 4, e), e) case (final first, final count)) {
      for (var n = 0; n < count; n++) {
        if (d.getUint16(first + n * 12, e) == 0x0112) {
          final v = d.getUint16(first + n * 12 + 8, e);
          return v >= 1 && v <= 8 ? v : 1;
        }
      }
    }
    return 1;
  }
  return 1;
}

/// Onde a foto foi tirada, em graus, ou null.
({double lat, double lon})? photoPoint(Uint8List b) {
  for (var i = 0; i + 8 < b.length; i++) {
    final Endian e;
    if (b[i] == 0x49 && b[i + 1] == 0x49 && b[i + 2] == 0x2A && b[i + 3] == 0) {
      e = Endian.little;
    } else if (b[i] == 0x4D && b[i + 1] == 0x4D && b[i + 2] == 0 && b[i + 3] == 0x2A) {
      e = Endian.big;
    } else {
      continue;
    }
    if (_pointIn(ByteData.sublistView(b), i, e) case final p?) return p;
  }
  return null;
}

({double lat, double lon})? _pointIn(ByteData d, int start, Endian e) {
  final ifd = _directory(d, start, d.getUint32(start + 4, e), e);
  if (ifd == null) return null;
  final (first, count) = ifd;
  for (var n = 0; n < count; n++) {
    if (d.getUint16(first + n * 12, e) != 0x8825) continue;
    final gps = _directory(d, start, d.getUint32(first + n * 12 + 8, e), e);
    if (gps == null) return null;
    double? lat, lon;
    var south = false, west = false;
    for (var g = 0; g < gps.$2; g++) {
      final at = gps.$1 + g * 12;
      double? degrees() {
        final v = start + d.getUint32(at + 8, e);
        if (d.getUint16(at + 2, e) != 5 || d.getUint32(at + 4, e) < 3 || v + 24 > d.lengthInBytes) return null;
        var sum = 0.0;
        for (final (k, unit) in const [1, 60, 3600].indexed) {
          final below = d.getUint32(v + k * 8 + 4, e);
          if (below != 0) sum += d.getUint32(v + k * 8, e) / below / unit;
        }
        return sum;
      }

      switch (d.getUint16(at, e)) {
        case 1:
          south = d.getUint8(at + 8) == 0x53;
        case 2:
          lat = degrees();
        case 3:
          west = d.getUint8(at + 8) == 0x57;
        case 4:
          lon = degrees();
      }
    }
    if (lat == null || lon == null || lat > 90 || lon > 180 || (lat == 0 && lon == 0)) return null;
    return (lat: south ? -lat : lat, lon: west ? -lon : lon);
  }
  return null;
}
