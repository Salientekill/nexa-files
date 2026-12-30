import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/bad_photos.dart';
import 'package:nexa_files/core/collage.dart';
import 'package:nexa_files/core/faces.dart';
import 'package:nexa_files/core/heic.dart';
import 'package:nexa_files/core/id_photo.dart';
import 'package:nexa_files/core/map_tiles.dart';
import 'package:nexa_files/core/memories.dart';
import 'package:nexa_files/core/photo_location.dart';
import 'package:nexa_files/core/photo_map.dart';
import 'package:nexa_files/core/photo_out.dart';
import 'package:nexa_files/core/qr_read.dart';
import 'package:package_info_plus/package_info_plus.dart';

const _dir = 'test/fixtures/foto';
Uint8List _bytes(String name) => File('$_dir/$name').readAsBytesSync();

AnalysisItem _item(String path, DateTime when) => AnalysisItem(path: path, size: 1, modified: when);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null; // o teste do mapa fala com um servidor neste computador

  group('neste dia', () {
    final now = DateTime(2026, 12, 30, 9);

    test('a data do nome vale mais que a do arquivo', () {
      final copied = DateTime(2026, 5, 1);
      expect(photoDay('IMG_20231230_101112.jpg', copied), DateTime(2023, 12, 30));
      expect(photoDay('PXL_20201230_101112345.jpg', copied), DateTime(2020, 12, 30));
      expect(photoDay('IMG-20191230-WA0007.jpg', copied), DateTime(2019, 12, 30));
      expect(photoDay('WhatsApp Image 2022-12-30 at 10.jpeg', copied), DateTime(2022, 12, 30));
      expect(photoDay('120231230.jpg', copied), copied);
      expect(photoDay('20230631.jpg', copied), copied, reason: '31 de junho não existe');
      expect(photoDay('20301230.jpg', copied), copied, reason: 'do futuro');
    });

    test('agrupa por ano, sem hoje, prints e ocultas', () {
      final list = memoriesOf(
        [
          _item('/a/IMG_20251230_1.jpg', now),
          _item('/a/IMG_20231230_1.jpg', now),
          _item('/a/IMG_20231230_2.jpg', now),
          _item('/a/IMG_20261230_1.jpg', now),
          _item('/a/IMG_20231231_1.jpg', now),
          _item('/a/Screenshots/Screenshot_20221230.jpg', now),
          _item('/oculta/IMG_20211230_1.jpg', now),
          _item('/a/foto.jpg', DateTime(2018, 12, 30, 5)),
        ],
        now,
        hidden: const ['/oculta'],
      );
      expect([for (final m in list) (m.years, m.photos.length)], [(1, 1), (3, 2), (8, 1)]);
    });

    test('29 de fevereiro aparece no dia 28 dos outros anos', () {
      final photos = [_item('/a/IMG_20240229_1.jpg', now)];
      expect(memoriesOf(photos, DateTime(2026, 2, 28)), hasLength(1));
      expect(memoriesOf(photos, DateTime(2028, 2, 28)), isEmpty);
      expect(memoriesOf(photos, DateTime(2028, 2, 29)), hasLength(1));
    });
  });

  group('montagem', () {
    test('cada modelo cobre tudo, sem sobrar nem repetir', () {
      for (var n = collageMin; n <= collageMax; n++) {
        for (final model in collageModels[n]!) {
          expect(model, hasLength(n));
          expect(model.fold(0.0, (s, r) => s + r.width * r.height), closeTo(1, 1e-9));
          for (final (i, a) in model.indexed) {
            for (final b in model.skip(i + 1)) {
              final both = a.deflate(1e-6).intersect(b.deflate(1e-6));
              expect(both.width <= 0 || both.height <= 0, isTrue, reason: '$n: $a $b');
            }
          }
        }
      }
    });

    test('a borda é igual por fora e entre as fotos', () {
      final cells = collageCells(collageModels[4]!.first, const ui.Size(100, 100), 10);
      expect(cells.first, const ui.Rect.fromLTRB(10, 10, 45, 45));
      expect(cells.last, const ui.Rect.fromLTRB(55, 55, 90, 90));
    });

    test('a foto cobre a janela e não passa da borda ao arrastar', () {
      const photo = ui.Size(400, 200), cell = ui.Size(100, 100);
      final p = CollagePhoto('a');
      expect(p.source(photo, cell), const ui.Rect.fromLTWH(100, 0, 200, 200));
      p.pan(const ui.Offset(1000, 50), photo, cell);
      expect(p.source(photo, cell), const ui.Rect.fromLTWH(0, 0, 200, 200));
      p.pan(const ui.Offset(-10, 0), photo, cell);
      expect(p.source(photo, cell).left, closeTo(20, 1e-6), reason: 'responde logo, sem folga da batida na borda');
      p.zoom = 2;
      expect(p.source(photo, cell).width, 100);
    });

    test('a proporção livre segue as fotos', () {
      expect(bestRatio(collageModels[2]![0], [.75, .75]), closeTo(1.5, .03));
      expect(bestRatio(collageModels[2]![1], [1.5, 1.5]), closeTo(.75, .03));
    });
  });

  group('foto 3x4', () {
    test('a folha 10x15 leva 8 fotos 3x4, com espaço para cortar', () {
      final s = idSheet(IdPhotoSize.s3x4);
      expect((s.photos.length, s.width, s.height), (8, 1772, 1181));
      expect(s.photos.first.width, 354);
      expect(s.photos.first.height, 472);
      for (final (i, a) in s.photos.indexed) {
        expect((ui.Offset.zero & ui.Size(s.width.toDouble(), s.height.toDouble())).intersect(a), a);
        for (final b in s.photos.skip(i + 1)) {
          expect(a.inflate(10).overlaps(b), isFalse);
        }
      }
      expect(idSheet(IdPhotoSize.s5x7).photos.length, greaterThanOrEqualTo(2));
      expect(idSheet(IdPhotoSize.s2x2).photos.length, 2);
    });

    test('a cabeça ocupa 70% e fica no meio; sem passar de baixo da foto', () {
      Face face(ui.Rect box) => (box: box, leftEye: box.center, rightEye: box.center, score: 1);
      const photo = ui.Size(1000, 1500);
      final f = face(const ui.Rect.fromLTWH(400, 400, 200, 260)), c = idCrop(photo, IdPhotoSize.s3x4, f);
      expect(c.center.dx, closeTo(500, 1e-6));
      expect(c.width / c.height, closeTo(.75, 1e-9));
      expect((660 - (400 - 78)) / c.height, closeTo(.7, 1e-9));
      final low = idCrop(photo, IdPhotoSize.s3x4, face(const ui.Rect.fromLTWH(400, 1100, 200, 260)));
      expect(low.bottom, lessThanOrEqualTo(1500.0001));
      expect(low.height, greaterThan(338));
    });

    test('o JPEG diz que tem 300 pontos por polegada', () async {
      final r = ui.PictureRecorder();
      ui.Canvas(r).drawPaint(ui.Paint()..color = const ui.Color(0xFF336699));
      final out = await encodeJpeg(await r.endRecording().toImage(20, 10), dpi: 300);
      expect(out.sublist(13, 18), [1, 1, 44, 1, 44]);
    });
  });

  group('HEIC', () {
    test('o EXIF passa para o JPG, com a foto em pé', () {
      final tiff = heicExif(_bytes('lugar.heic'))!;
      final jpeg = jpegWithExif(_bytes('semlugar.jpg'), tiff);
      final p = photoPoint(jpeg)!;
      expect(p.lat, closeTo(-19.92, .001));
      expect(p.lon, closeTo(-43.94, .001));
      expect(latin1.decode(jpeg), contains('2023:12:30 10:11:12'));
      expect(withoutMetadata(jpeg)!.length, lessThan(jpeg.length));
      expect(withoutMetadata(jpeg)!.sublist(2, 4), isNot([0xFF, 0xE1]), reason: 'orientação 1 não precisa ser dita');
      expect(heicExif(_bytes('semexif.heic')), isNull);
    });

    test('arquivo cortado ou estranho não quebra', () {
      final b = _bytes('lugar.heic'), r = Random(3);
      for (var i = 0; i < 300; i++) {
        final bad = Uint8List.fromList(b.sublist(0, 20 + r.nextInt(b.length - 20)));
        for (var k = 0; k < 4; k++) {
          bad[r.nextInt(min(bad.length, 600))] = r.nextInt(256);
        }
        expect(() => heicExif(bad), returnsNormally);
        expect(() => photoPoint(bad), returnsNormally);
      }
    });
  });

  group('mapa', () {
    test('lê o lugar do JPG e do HEIC', () {
      for (final f in ['lugar.jpg', 'lugar.heic']) {
        expect(photoPoint(_bytes(f))!.lat, closeTo(-19.92, .001), reason: f);
      }
      expect(photoPoint(_bytes('semlugar.jpg')), isNull);
    });

    test('os quadros do mapa: diz quem é, guarda e não pede de novo; sem internet usa o guardado', () async {
      PackageInfo.setMockInitialValues(
        appName: 'a',
        packageName: 'a',
        version: '1.19.0',
        buildNumber: '1',
        buildSignature: '',
      );
      final dir = Directory.systemTemp.createTempSync('mapa');
      addTearDown(() => dir.deleteSync(recursive: true));
      final asked = <String>[], agents = <String?>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) {
        asked.add(r.uri.path);
        agents.add(r.headers.value(HttpHeaders.userAgentHeader));
        r.response.statusCode = r.uri.path.contains('/9/') ? 404 : 200;
        r.response.add([1, 2, 3]);
        r.response.close();
      });
      final tiles = MapTiles(
        dir: Future.value(dir),
        base: Uri.parse('http://127.0.0.1:${server.port}'),
        client: HttpClient(),
      );
      expect(await Future.wait([tiles.tile(6, 1, 2), tiles.tile(6, 1, 2)]), [
        [1, 2, 3],
        [1, 2, 3],
      ]);
      expect(await tiles.tile(6, 1, 2), [1, 2, 3]);
      expect(asked, ['/6/1/2.png']);
      expect(agents.single, startsWith('NexaFiles/1.19.0 (+https://'));
      expect(await tiles.tile(6, 9, 9), isNull);
      expect(tiles.offline, isFalse);
      await server.close(force: true);
      File('${dir.path}/6_1_2.png').setLastModifiedSync(DateTime.now().subtract(const Duration(days: 9)));
      expect(await tiles.tile(6, 1, 2), [1, 2, 3], reason: 'velho, mas melhor que nada');
      expect(tiles.offline, isTrue);
      tiles.close();
    });

    test('ida e volta da projeção', () {
      final p = project(-19.92, -43.94), back = unproject(p);
      expect(back.lat, closeTo(-19.92, 1e-6));
      expect(back.lon, closeTo(-43.94, 1e-6));
    });

    test('junta o que está perto e separa ao ampliar', () {
      PlacedPhoto at(double lat, double lon) => (item: _item('/a/$lat$lon.jpg', DateTime(2025)), lat: lat, lon: lon);
      final photos = [for (var i = 0; i < 5; i++) at(-19.92 + i * .0001, -43.94), at(-19.98, -44.0), at(38.72, -9.14)];
      expect([for (final c in clusterPhotos(photos, 4)) c.photos.length], [6, 1]);
      expect([for (final c in clusterPhotos(photos, 13)) c.photos.length], [5, 1, 1]);
      final fit = fitPoints([for (final p in photos) project(p.lat, p.lon)], const ui.Size(400, 600));
      expect(fit.zoom, inInclusiveRange(1, 5));
    });

    test('o nome da cidade vem da lista do app', () async {
      final text = utf8.decode(gzip.decode(File('assets/cidades.gz').readAsBytesSync()));
      final places = Places.parse(text);
      expect(places.near(-19.92, -43.94), 'Belo Horizonte');
      expect(places.near(-21.11, -44.17), 'Tiradentes');
      expect(places.near(-30, -20), isNull, reason: 'no meio do mar');
    });
  });

  group('QR Code', () {
    testWidgets('lê de uma foto torta e acha dois na mesma imagem', (tester) async {
      await tester.runAsync(() async {
        final one = await readQrCodes('$_dir/qr.jpg');
        expect(parseQr(one.single.text), isA<QrWifi>().having((w) => w.password, 'senha', 's3nh;a'));
        expect(one.single.corners, hasLength(4));
        final two = await readQrCodes('$_dir/qr2.png');
        expect({for (final f in two) f.text}, {'https://nexafiles.example/a', 'tel:+5531999990000'});
        expect(await readQrCodes('$_dir/semlugar.jpg'), isEmpty);
      });
    });

    test('Wi-Fi', () {
      final w = parseQr(r'WIFI:S:Bar\;do\:Zé;T:WPA;P:a\\b;H:true;;') as QrWifi;
      expect((w.name, w.password, w.type, w.hidden), ('Bar;do:Zé', r'a\b', 'WPA', true));
      expect((parseQr('WIFI:T:nopass;S:Praça;;') as QrWifi).open, isTrue);
      expect(parseQr('WIFI:T:WPA;P:x;;'), isA<QrText>());
    });

    test('Pix: nome, valor e soma de verificação', () {
      const body =
          '00020126360014BR.GOV.BCB.PIX0114+5531999990000520400005303986540510.505802BR5911ANA DA CASA6014BELO HORIZONTE62070503***6304';
      final good = '$body${crc16(body).toRadixString(16).toUpperCase().padLeft(4, '0')}';
      final p = parseQr(good) as QrPix;
      expect((p.name, p.city, p.amount, p.valid), ('ANA DA CASA', 'BELO HORIZONTE', 10.5, true));
      expect((parseQr(good.replaceFirst('10.50', '90.50')) as QrPix).valid, isFalse);
      expect(parseQr('000201BR.GOV.BCB.PIX99'), isA<QrText>());
      expect(crc16('123456789'), 0x29B1);
    });

    test('contato, link, telefone e texto', () {
      final c = parseQr(
        'BEGIN:VCARD\nVERSION:3.0\nN:Silva;Ana;;;\nTEL;TYPE=CELL:+55 31 9\nitem1.EMAIL:a@b.c\nORG:Casa;X\nEND:VCARD',
      ) as QrContact;
      expect((c.name, c.phones.single, c.mails.single, c.company), ('Ana Silva', '+55 31 9', 'a@b.c', 'Casa X'));
      expect((parseQr('MECARD:N:Silva,Ana;TEL:123;;') as QrContact).name, 'Ana Silva');
      expect((parseQr('https://www.site.com.br/a?b=1') as QrLink).title, 'site.com.br');
      expect((parseQr('https://site.com') as QrLink).suspicious, isFalse);
      expect((parseQr('http://site.com') as QrLink).suspicious, isTrue);
      expect((parseQr('https://xn--ppal-4ve.com') as QrLink).suspicious, isTrue);
      expect((parseQr('www.site.com.br') as QrLink).raw, 'https://www.site.com.br');
      expect((parseQr('tel:+5531') as QrLink).kind, QrLinkKind.phone);
      expect(parseQr('javascript:alert(1)'), isA<QrText>());
      expect(parseQr('intent://x#Intent;end'), isA<QrText>());
      expect(parseQr('file:///sdcard/a'), isA<QrText>());
      expect(parseQr('olá mundo'), isA<QrText>());
    });
  });

  group('rostos', () {
    test('lê a saída do modelo e junta os repetidos', () {
      Map<String, List<num>> empty() => {
        for (final s in [8, 16, 32])
          for (final (k, w) in [('cls', 1), ('obj', 1), ('bbox', 4), ('kps', 10)])
            '${k}_$s': List<num>.filled((640 ~/ s) * (640 ~/ s) * w, 0),
      };
      final out = empty(), i = 5 * 20 + 7; // linha 5, coluna 7 do passo de 32
      out['cls_32']![i] = .9;
      out['obj_32']![i] = .9;
      out['bbox_32']!.setRange(i * 4, i * 4 + 4, [.5, .5, 1, 1]);
      final f = readFaces(out, scale: 2, at: const ui.Offset(10, 20)).single;
      expect(f.box.center, const ui.Offset(7.5 * 64 + 10, 5.5 * 64 + 20));
      expect(f.box.width, closeTo(e * 64, 1e-6));
      final near = (box: f.box.shift(const ui.Offset(9, 0)), leftEye: f.leftEye, rightEye: f.rightEye, score: .7);
      final far = (box: f.box.shift(const ui.Offset(500, 0)), leftEye: f.leftEye, rightEye: f.rightEye, score: .7);
      expect(onePerFace([near, f, far]), [f, far]);
      expect(onePerFace([near], [f, far]), [near, far], reason: 'o da foto inteira vale mais, mesmo com nota menor');
      expect(facePasses(800, 600), hasLength(1));
      expect(facePasses(3000, 2000), hasLength(5));
    });
  });

  group('fotos ruins', () {
    const w = 600, h = 450;
    final random = Random(1);
    // Manchas de tons variados: detalhe por toda parte, como numa foto de verdade.
    final base = [for (var i = 0; i < (w ~/ 6 + 2) * (h ~/ 6 + 2); i++) 40 + random.nextInt(170)];
    int tone(int x, int y) => base[(y ~/ 6) * (w ~/ 6 + 2) + x ~/ 6];
    Uint8List photo((int, int, int) Function(int x, int y) color) {
      final out = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final p = (y * w + x) * 4;
          final (r, g, b) = color(x, y);
          out.setAll(p, [r, g, b, 255]);
        }
      }
      return out;
    }

    test('nítida passa; tremida, escura e com dedo não', () {
      (int, int, int) grey(int v) => (v, v, v);
      expect(judgePhoto(photo((x, y) => grey(tone(x, y))), w, h), isNull);
      expect(
        judgePhoto(
          photo((x, y) {
            var s = 0;
            for (var k = 0; k < 13; k++) {
              s += tone(min(w - 1, x + k), y);
            }
            return grey(s ~/ 13);
          }),
          w,
          h,
        ),
        BadPhoto.shaky,
      );
      expect(judgePhoto(photo((x, y) => grey(tone(x, y) ~/ 14)), w, h), BadPhoto.dark);
      expect(judgePhoto(photo((x, y) => x < 220 && y > 180 ? (170, 80, 70) : grey(tone(x, y))), w, h), BadPhoto.finger);
      // Céu do pôr do sol, de ponta a ponta: não é dedo.
      expect(judgePhoto(photo((x, y) => y < 180 ? (200, 100, 80) : grey(tone(x, y))), w, h), isNull);
      // Fundo liso com um assunto nítido.
      expect(
        judgePhoto(photo((x, y) => x > 200 && x < 420 && y > 100 && y < 400 ? grey(tone(x, y)) : grey(150)), w, h),
        isNull,
      );
    });
  });
}
