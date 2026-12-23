import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nexa_files/core/ink.dart';
import 'package:nexa_files/core/pdf_sign.dart';
import 'package:pdfrx/pdfrx.dart';

/// PDF mínimo, montado à mão. [content] é o fluxo da página; [extra] entra no dicionário dela.
Uint8List _pdf({int pages = 1, String content = '', String extra = '', String box = '0 0 600 800'}) {
  final objects = <String>[
    '<</Type/Catalog/Pages 2 0 R>>',
    '<</Type/Pages/Count $pages/Kids[${[for (var i = 0; i < pages; i++) '${4 + i} 0 R'].join(' ')}]>>',
    '<</Length ${content.length}>>stream\n$content\nendstream',
    for (var i = 0; i < pages; i++) '<</Type/Page/Parent 2 0 R/MediaBox[$box]/Contents 3 0 R$extra>>',
  ];
  final out = StringBuffer('%PDF-1.7\n');
  final offsets = <int>[];
  for (final (i, o) in objects.indexed) {
    offsets.add(out.length);
    out.write('${i + 1} 0 obj\n$o\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final o in offsets) {
    out.write('${'$o'.padLeft(10, '0')} 00000 n \n');
  }
  out.write('trailer<</Size ${objects.length + 1}/Root 1 0 R>>\nstartxref\n$xref\n%%EOF\n');
  return latin1.encode(out.toString());
}

/// O mesmo PDF pedindo [password] para abrir (RC4 de 40 bits, o mais simples do formato).
Uint8List _locked(String password) {
  const filler = [
    0x28, 0xBF, 0x4E, 0x5E, 0x4E, 0x75, 0x8A, 0x41, 0x64, 0x00, 0x4E, 0x56, 0xFF, 0xFA, 0x01, 0x08, //
    0x2E, 0x2E, 0x00, 0xB6, 0xD0, 0x68, 0x3E, 0x80, 0x2F, 0x0C, 0xA9, 0xFE, 0x64, 0x53, 0x69, 0x7A,
  ];
  List<int> rc4(List<int> key, List<int> data) {
    final s = [for (var i = 0; i < 256; i++) i];
    for (var i = 0, j = 0; i < 256; i++) {
      j = (j + s[i] + key[i % key.length]) & 255;
      final t = s[i];
      s[i] = s[j];
      s[j] = t;
    }
    var i = 0, j = 0;
    return [
      for (final b in data)
        () {
          i = (i + 1) & 255;
          j = (j + s[i]) & 255;
          final t = s[i];
          s[i] = s[j];
          s[j] = t;
          return b ^ s[(s[i] + s[j]) & 255];
        }(),
    ];
  }

  String hex(List<int> b) => '<${b.map((v) => v.toRadixString(16).padLeft(2, '0')).join()}>';
  final pass = [...latin1.encode(password), ...filler].sublist(0, 32), id = List.filled(16, 7);
  final owner = rc4(md5.convert(pass).bytes.sublist(0, 5), pass);
  final key = md5.convert([...pass, ...owner, 0xFC, 0xFF, 0xFF, 0xFF, ...id]).bytes.sublist(0, 5);
  final content = latin1.encode('0 0 0 rg 60 700 480 20 re f');
  final cipher = rc4(md5.convert([...key, 3, 0, 0, 0, 0]).bytes.sublist(0, 10), content);
  final objects = [
    '<</Type/Catalog/Pages 2 0 R>>',
    '<</Type/Pages/Count 1/Kids[4 0 R]>>',
    '<</Length ${cipher.length}>>stream\n${latin1.decode(cipher)}\nendstream',
    '<</Type/Page/Parent 2 0 R/MediaBox[0 0 600 800]/Contents 3 0 R>>',
    '<</Filter/Standard/V 1/R 2/P -4/O${hex(owner)}/U${hex(rc4(key, filler))}>>',
  ];
  final out = StringBuffer('%PDF-1.4\n'), offsets = <int>[];
  for (final (i, o) in objects.indexed) {
    offsets.add(out.length);
    out.write('${i + 1} 0 obj\n$o\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 6\n0000000000 65535 f \n');
  for (final o in offsets) {
    out.write('${'$o'.padLeft(10, '0')} 00000 n \n');
  }
  out.write('trailer<</Size 6/Root 1 0 R/Encrypt 5 0 R/ID[${hex(id)}${hex(id)}]>>\nstartxref\n$xref\n%%EOF\n');
  return latin1.encode(out.toString());
}

const _out = String.fromEnvironment('SIGN_OUT');

/// A página como a pessoa vê, com 300 de largura.
Future<img.Image> _render(Uint8List pdf, {int page = 0, String? name, String? password}) async {
  final doc = await PdfDocument.openData(pdf, passwordProvider: password == null ? null : () => password);
  try {
    final p = doc.pages[page], h = 300 * p.height / p.width;
    final r = (await p.render(fullWidth: 300, fullHeight: h, backgroundColor: 0xFFFFFFFF))!;
    final im = img.Image.fromBytes(
      width: r.width,
      height: r.height,
      bytes: Uint8List.fromList(r.pixels).buffer,
      numChannels: 4,
      order: img.ChannelOrder.bgra,
    );
    r.dispose();
    if (_out.isNotEmpty && name != null) File('$_out/$name.png').writeAsBytesSync(img.encodePng(im));
    return im;
  } finally {
    await doc.dispose();
  }
}

/// Retângulo do que não é branco, em fração da página.
Rectangle<double>? _box(img.Image im) {
  var x0 = im.width, y0 = im.height, x1 = -1, y1 = -1;
  for (final p in im) {
    if (p.r > 200 && p.g > 200 && p.b > 200) continue;
    x0 = min(x0, p.x);
    y0 = min(y0, p.y);
    x1 = max(x1, p.x);
    y1 = max(y1, p.y);
  }
  if (x1 < 0) return null;
  return Rectangle.fromPoints(Point(x0 / im.width, y0 / im.height), Point((x1 + 1) / im.width, (y1 + 1) / im.height));
}

void _near(Rectangle<double>? r, double left, double top, double right, double bottom, [double tol = .012]) {
  expect(r, isNotNull);
  expect(r!.left, closeTo(left, tol), reason: '$r');
  expect(r.top, closeTo(top, tol), reason: '$r');
  expect(r.right, closeTo(right, tol), reason: '$r');
  expect(r.bottom, closeTo(bottom, tol), reason: '$r');
}

/// Assinatura de mentira: um L bem marcado (para saber o lado) e uma onda.
Ink _ink() {
  final l = [for (var i = 0; i <= 20; i++) (x: 10.0, y: 10.0 + i * 5, t: i * 8.0)];
  final wave = [for (var i = 0; i <= 60; i++) (x: 10.0 + i * 5, y: 110 - 20 * sin(i / 6).abs(), t: 300 + i * 8.0)];
  return Ink.fromRaw([l, wave], pen: 6)!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tmp = Directory.systemTemp.createTempSync('sign_');
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tmp.path,
    );
  });

  PdfMark mark(Ink ink, {int page = 0, double x = .2, double y = .5, double w = .4, int color = 0x1B3FA8}) =>
      PdfMark(page: page, x: x, y: y, width: w, aspect: ink.height, color: color, ink: ink);

  test('traço: recortado ao desenho, guarda e volta igual', () {
    final ink = _ink();
    expect(ink.height, closeTo(.34, .03));
    final all = ink.strokes.expand((s) => s);
    expect(all.map((p) => p.x + p.r).reduce(max), closeTo(1, 1e-6));
    expect(all.map((p) => p.x - p.r).reduce(min), closeTo(0, 1e-6));
    final back = Ink.fromJson(jsonDecode('$ink') as Map<String, Object?>);
    expect('$back', '$ink');
    expect(Ink.fromRaw([]), isNull);
    expect(
      Ink.fromRaw([
        [(x: 5, y: 5, t: 0)],
      ])!.height,
      closeTo(1, .01),
      reason: 'um toque vira um ponto',
    );
  });

  test('assinatura no lugar, no tamanho e na cor certos, sem mexer no original', () async {
    final pdf = _pdf(content: '0 0 0 rg 60 700 480 20 re f'), ink = _ink();
    final signed = await stampPdf(pdf, [mark(ink)]);
    expect(signed.sublist(0, pdf.length), pdf, reason: 'o original continua inteiro no começo do arquivo');
    final im = await _render(signed, name: 'assinatura');
    img.fillRect(im, x1: 0, y1: 0, x2: 299, y2: 60, color: img.ColorRgb8(255, 255, 255)); // a faixa que já existia
    _near(_box(im), .2, .5, .6, .5 + .4 * ink.height * 600 / 800);
    final px = im.firstWhere((p) => p.r < 60 && p.b > 140);
    expect(px.g, lessThan(100));
    // O L fica à esquerda: não saiu espelhado.
    var left = 0, right = 0;
    for (final p in im) {
      if (p.r > 200) continue;
      if (p.y > 203 && p.y < 212) p.x < 90 ? left++ : right++;
    }
    expect(left, greaterThan(right));
  });

  test('páginas giradas, recortadas e com o sistema de coordenadas deixado torto', () async {
    final ink = _ink();
    for (final (name, pdf) in [
      for (final r in [90, 180, 270]) ('giro $r', _pdf(extra: '/Rotate $r')),
      ('recorte', _pdf(extra: '/CropBox[100 200 500 700]')),
      ('origem fora do zero', _pdf(box: '-300 50 300 850')),
      ('escala esquecida', _pdf(content: '.5 0 0 -.5 30 700 cm')),
      ('q sem Q', _pdf(content: 'q 2 0 0 2 10 10 cm')),
    ]) {
      final doc = await PdfDocument.openData(pdf);
      final ratio = doc.pages.first.width / doc.pages.first.height;
      await doc.dispose();
      final im = await _render(await stampPdf(pdf, [mark(ink)]), name: name);
      final box = _box(im);
      printOnFailure(name);
      _near(box, .2, .5, .6, .5 + .4 * ink.height * ratio);
    }
  });

  test('data e nome com acento viram texto de verdade, dentro da caixa', () async {
    const text = 'João Conceição, 22/12/2026';
    final signed = await stampPdf(_pdf(), [
      const PdfMark(page: 0, x: .1, y: .3, width: .6, aspect: .1, baseline: .78, color: 0x111111, text: text),
    ]);
    final box = _box(await _render(signed, name: 'texto'))!;
    expect(box.left, closeTo(.1, .01));
    expect(box.right, closeTo(.7, .01));
    expect(box.top, greaterThan(.29));
    expect(box.bottom, lessThan(.3 + .6 * .1 * 600 / 800 + .01));
    final doc = await PdfDocument.openData(signed);
    expect((await doc.pages.first.loadText())!.fullText.trim(), text);
    await doc.dispose();
    expect(standardFontCovers(text), isTrue);
    expect(standardFontCovers('山田'), isFalse);
  });

  test('texto fora do alfabeto latino entra como imagem, com o fundo transparente', () async {
    final bgra = Uint8List(40 * 20 * 4);
    for (var y = 0; y < 20; y++) {
      for (var x = 0; x < 20; x++) {
        bgra.setAll((y * 40 + x) * 4, [0, 0, 200, 255]); // metade esquerda vermelha
      }
    }
    final signed = await stampPdf(_pdf(content: '0 1 0 rg 0 0 600 800 re f'), [
      PdfMark(page: 0, x: .2, y: .2, width: .4, aspect: .5, color: 0, picture: (bgra: bgra, width: 40, height: 20)),
    ]);
    final im = await _render(signed, name: 'imagem');
    expect(im.getPixel(90, 100).r, greaterThan(150));
    expect(im.getPixel(150, 100).g, greaterThan(200), reason: 'a metade transparente mostra a página');
  });

  test('rubrica em várias páginas; página que não existe é recusada', () async {
    final ink = _ink(), pdf = _pdf(pages: 3);
    final signed = await stampPdf(pdf, [mark(ink), mark(ink, page: 2)]);
    expect(_box(await _render(signed)), isNotNull);
    expect(_box(await _render(signed, page: 1)), isNull);
    expect(_box(await _render(signed, page: 2)), isNotNull);
    await expectLater(stampPdf(pdf, [mark(ink, page: 7)]), throwsA(isA<PdfSignException>()));
    await expectLater(stampPdf(utf8.encode('não é pdf'), [mark(ink)]), throwsA(isA<PdfSignException>()));
  });

  test('o traço não tem falhas e ocupa pouco no arquivo', () async {
    // Uma volta inteira, como a de um "o", com a caneta grossa.
    final ring = Ink.fromRaw([
      [for (var i = 0; i <= 80; i++) (x: 100 + 60 * cos(i * pi / 40), y: 100 + 60 * sin(i * pi / 40), t: i * 10.0)],
    ], pen: 12)!;
    final pdf = _pdf(), signed = await stampPdf(pdf, [mark(ring, x: .1, y: .1, w: .8, color: 0)]);
    expect(signed.length - pdf.length, lessThan(16000));
    final im = await _render(signed, name: 'volta');
    // No meio da espessura, andando pela volta, é tudo tinta.
    for (var i = 0; i < 360; i++) {
      final a = i * pi / 180, r = 120 * 60 / 66;
      final p = im.getPixel((150 + r * cos(a)).round(), (40 + 120 + r * sin(a)).round());
      expect(p.r, lessThan(90), reason: 'falha em $i graus');
    }
  });

  test('PDF com senha: assina com a certa, continua pedindo, recusa a errada', () async {
    final ink = _ink(), pdf = _locked('teste');
    if (_out.isNotEmpty) File('$_out/com-senha.pdf').writeAsBytesSync(pdf);
    final signed = await stampPdf(pdf, [mark(ink)], password: 'teste');
    final im = await _render(signed, password: 'teste');
    expect(im.getPixel(150, 45).r, lessThan(60), reason: 'o conteúdo de antes continua lá');
    img.fillRect(im, x1: 0, y1: 0, x2: 299, y2: 60, color: img.ColorRgb8(255, 255, 255));
    _near(_box(im), .2, .5, .6, .5 + .4 * ink.height * 600 / 800);
    for (final wrong in [null, 'outra']) {
      await expectLater(
        stampPdf(signed, [mark(ink)], password: wrong),
        throwsA(isA<PdfSignException>().having((e) => e.password, 'password', isTrue)),
      );
    }
  });

  test('assinar duas vezes mantém a primeira', () async {
    final ink = _ink();
    final once = await stampPdf(_pdf(), [mark(ink, y: .1)]);
    final twice = await stampPdf(once, [mark(ink, y: .7)]);
    final box = _box(await _render(twice))!;
    expect(box.top, closeTo(.1, .012));
    expect(box.bottom, greaterThan(.7));
  });
}
