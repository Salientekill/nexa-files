import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show Endian;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nexa_files/core/entry_info.dart';
import 'package:nexa_files/core/photo_location.dart';

/// Foto com câmera, data, orientação e, se [gps], Belo Horizonte.
Uint8List located({bool gps = true, int orientation = 6}) {
  final im = img.Image(width: 64, height: 48);
  for (final p in im) {
    p.setRgb(p.x * 4, p.y * 5, 120);
  }
  im.exif.imageIfd
    ..['Make'] = 'Nexa'
    ..['Model'] = 'Teste 1'
    ..orientation = orientation;
  im.exif.exifIfd['DateTimeOriginal'] = '2026:12:20 16:42:00';
  if (gps) {
    im.exif.gpsIfd
      ..['GPSLatitudeRef'] = 'S'
      ..['GPSLatitude'] = img.IfdValueRational.list([img.Rational(19, 1), img.Rational(55, 1), img.Rational(12, 1)])
      ..['GPSLongitudeRef'] = 'W'
      ..['GPSLongitude'] = img.IfdValueRational.list([img.Rational(43, 1), img.Rational(56, 1), img.Rational(9, 1)]);
  }
  return img.encodeJpg(im, quality: 90);
}

/// [jpeg] com um bloco APP1 de XMP logo no começo.
Uint8List withXmp(Uint8List jpeg, String xml) {
  final body = [...latin1.encode('http://ns.adobe.com/xap/1.0/\x00'), ...utf8.encode(xml)], n = body.length + 2;
  return Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE1, n >> 8, n & 255, ...body, ...jpeg.skip(2)]);
}

List<int> pixels(Uint8List jpeg) => img.decodeImage(jpeg)!.toUint8List();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('nexa_local');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('EXIF: some a localização; câmera, data, orientação, tamanho e pixels ficam', () {
    final before = located(), after = Uint8List.fromList(before);
    expect(exifSummary(before)!.lat!.abs(), closeTo(19.92, .01));
    expect(hasLocation(before), isTrue);
    expect(eraseLocation(after), isTrue);
    expect(hasLocation(after), isFalse);
    final e = exifSummary(after)!;
    expect((e.lat, e.lon), (null, null));
    expect((e.make, e.model, e.taken), ('Nexa', 'Teste 1', '20/12/2026 16:42'));
    expect(img.decodeJpgExif(after)!.imageIfd.orientation, 6);
    expect(after.length, before.length);
    expect(pixels(after), pixels(before));
    // O número do lugar não pode ficar solto no arquivo.
    final rational = Uint8List(8)
      ..buffer.asByteData().setUint32(0, 19)
      ..buffer.asByteData().setUint32(4, 1);
    bool holds(Uint8List b, List<int> what) =>
        Iterable<int>.generate(b.length - what.length)
            .any((i) => [for (var k = 0; k < what.length; k++) b[i + k] == what[k]].every((x) => x));
    final swapped = [19, 0, 0, 0, 1, 0, 0, 0];
    expect(holds(before, rational) || holds(before, swapped), isTrue);
    expect(holds(after, rational) || holds(after, swapped), isFalse);
  });

  test('sem GPS, ou com o bloco vazio, não há o que avisar', () {
    final plain = located(gps: false);
    expect(hasLocation(plain), isFalse);
    expect(eraseLocation(Uint8List.fromList(plain)), isFalse);
  });

  test('XMP: nos dois jeitos de escrever; o resto do texto fica', () {
    for (final xml in [
      '<x:xmpmeta><rdf:Description exif:GPSLatitude="19,55.2S" exif:GPSLongitude="43,56.1W" tiff:Make="Nexa"/></x:xmpmeta>',
      '<x:xmpmeta><exif:GPSLatitude>19,55.2S</exif:GPSLatitude><tiff:Make>Nexa</tiff:Make></x:xmpmeta>',
    ]) {
      final b = withXmp(located(gps: false), xml);
      expect(hasLocation(b), isTrue);
      eraseLocation(b);
      final text = latin1.decode(b);
      expect(text, isNot(contains('55.2S')));
      expect(text, isNot(contains('56.1W')));
      expect(text, contains('Nexa'));
      expect(hasLocation(b), isFalse);
      expect(img.decodeJpg(b), isNotNull);
    }
  });

  test('foto com movimento: o vídeo embutido também perde o lugar', () {
    final place = latin1.encode('+19.9200-043.9400/');
    final box = [0, 0, 0, 12 + place.length, 0xA9, ...latin1.encode('xyz'), 0, place.length, 0x15, 0xC7, ...place];
    final b = Uint8List.fromList([...located(), ...latin1.encode('....ftypmp42'), ...box, 1, 2, 3]);
    eraseLocation(b);
    expect(latin1.decode(b), isNot(contains('043.9400')));
    expect(b.sublist(b.length - 3), [1, 2, 3]);
  });

  test('HEIC e WebP: o bloco EXIF é achado onde estiver', () {
    final jpeg = located(), at = latin1.decode(jpeg).indexOf('Exif') + 6;
    final b = Uint8List.fromList([
      ...latin1.encode('....ftypheic....mdat'),
      ...jpeg.sublist(at, at + 400),
      ...List.filled(50, 7),
    ]);
    expect(hasLocation(b), isTrue);
    eraseLocation(b);
    expect(hasLocation(b), isFalse);
    expect(b.sublist(b.length - 50), everyElement(7));
  });

  test('WebP e TIFF grandes: a localização no fim do arquivo também é achada', () async {
    final jpeg = located(), at = latin1.decode(jpeg).indexOf('Exif') + 6;
    // WebP: o bloco EXIF vem depois da imagem.
    final webp = File('${dir.path}/a.webp')
      ..writeAsBytesSync([
        ...latin1.encode('RIFF....WEBPVP8X'),
        ...Uint8List(3 << 20),
        ...latin1.encode('EXIF....'),
        ...jpeg.sublist(at, at + 400),
      ]);
    // TIFF: o começo só aponta para a lista, gravada depois da imagem.
    const pad = 3 << 20;
    final tiff = Uint8List(pad + 100), d = ByteData.sublistView(tiff);
    tiff.setAll(0, [0x49, 0x49, 0x2A, 0]);
    d.setUint32(4, pad, Endian.little);
    d
      ..setUint16(pad, 1, Endian.little)
      ..setUint16(pad + 2, 0x8825, Endian.little)
      ..setUint16(pad + 4, 4, Endian.little)
      ..setUint32(pad + 6, 1, Endian.little)
      ..setUint32(pad + 10, pad + 20, Endian.little)
      ..setUint16(pad + 20, 1, Endian.little)
      ..setUint16(pad + 22, 2, Endian.little)
      ..setUint16(pad + 24, 5, Endian.little)
      ..setUint32(pad + 26, 3, Endian.little)
      ..setUint32(pad + 30, pad + 40, Endian.little);
    tiff[pad + 40] = 19;
    final tif = File('${dir.path}/b.tif')..writeAsBytesSync(tiff);
    final plain = File('${dir.path}/c.webp')..writeAsBytesSync(Uint8List(3 << 20));

    expect(await photosWithLocation([webp.path, tif.path, plain.path]), {webp.path, tif.path});
    final copies = await copiesWithoutLocation([webp.path, tif.path]);
    expect(await photosWithLocation([...copies.values]), isEmpty);
  });

  test('PNG: continua válido depois de apagar', () {
    final jpeg = located(), at = latin1.decode(jpeg).indexOf('Exif') + 6;
    final png = img.encodePng(img.Image(width: 20, height: 20)..clear(img.ColorRgb8(200, 10, 10)));
    final data = jpeg.sublist(at, at + 400), chunk = [...latin1.encode('eXIf'), ...data];
    final b = Uint8List.fromList([
      ...png.take(33), 0, 0, data.length >> 8, data.length & 255, ...chunk, 0, 0, 0, 0, ...png.skip(33), //
    ]);
    expect(eraseLocation(b), isTrue);
    expect(hasLocation(b), isFalse);
    expect(img.decodePng(b)!.getPixel(5, 5).r, 200);
    final clean = withoutMetadata(b)!;
    expect(latin1.decode(clean), isNot(contains('eXIf')));
    expect(img.decodePng(clean)!.getPixel(5, 5).r, 200);
  });

  test('tirar todos os dados: só ficam a imagem e a orientação', () {
    final before = Uint8List.fromList([
      ...withXmp(located(), '<x:xmpmeta>segredo</x:xmpmeta>'),
      ...latin1.encode('VIDEO'),
    ]);
    final after = withoutMetadata(before)!;
    final text = latin1.decode(after);
    for (final s in ['Nexa', '2026:12:20', 'segredo', 'VIDEO']) {
      expect(text, isNot(contains(s)));
    }
    expect(img.decodeJpgExif(after)!.imageIfd.orientation, 6);
    expect(pixels(after), pixels(before));
    expect(withoutMetadata(Uint8List.fromList([1, 2, 3, 4, 5])), isNull);
  });

  test('arquivo cortado ou bagunçado não quebra', () {
    final b = located();
    for (var n = 0; n < b.length; n += 7) {
      eraseLocation(Uint8List.fromList(b.sublist(0, n)));
      withoutMetadata(Uint8List.fromList(b.sublist(0, n)));
    }
    for (var i = 30; i < 260; i++) {
      eraseLocation(Uint8List.fromList(b)..[i] = 0xFF);
    }
  });

  test('cópias: mesmo nome, original intacto; só as que têm localização', () async {
    File file(String n, Uint8List b) => File('${dir.path}/$n')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(b);
    final a = file('a/praia.jpg', located()),
        c = file('b/praia.jpg', located()),
        d = file('sem.jpg', located(gps: false));
    final when = DateTime(2025, 2, 3, 4, 5);
    a.setLastModifiedSync(when);
    final found = await photosWithLocation([a.path, c.path, d.path, '${dir.path}/nota.txt', '${dir.path}/sumiu.jpg']);
    expect(found, {a.path, c.path});
    final copies = await copiesWithoutLocation(found);
    expect(copies.values.toSet(), hasLength(2));
    for (final p in copies.values) {
      expect(p, endsWith('praia.jpg'));
      expect(hasLocation(File(p).readAsBytesSync()), isFalse);
    }
    expect(File(copies[a.path]!).lastModifiedSync(), when);
    expect(hasLocation(a.readAsBytesSync()), isTrue);
    await cleanPhoto(a.path);
    expect(hasLocation(a.readAsBytesSync()), isFalse);
    expect(a.lastModifiedSync(), when);
  });
}
