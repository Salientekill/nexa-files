import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nexa_files/core/scan/sheet_detect.dart';
import 'package:nexa_files/core/scan/sheet_render.dart';

const _w = 900, _h = 1200;

/// Foto sintética: mesa, folha em perspectiva com texto, sombra e ruído de câmera.
Uint8List _photo({
  Quad? sheet,
  int desk = 80,
  int paper = 235,
  double shadow = 0,
  double grain = 6,
  bool table = false,
  bool clutter = false,
}) {
  final rnd = Random(7), out = Uint8List(_w * _h * 4);
  // Inverso do quadrilátero: resolve (u, v) por Newton na forma bilinear (basta para uma foto de teste).
  (double, double)? uv(double x, double y) {
    if (sheet == null) return null;
    final q = [for (final p in sheet) Point(p.x * _w, p.y * _h)];
    var u = .5, v = .5;
    for (var i = 0; i < 8; i++) {
      final px = (1 - v) * ((1 - u) * q[0].x + u * q[1].x) + v * ((1 - u) * q[3].x + u * q[2].x) - x;
      final py = (1 - v) * ((1 - u) * q[0].y + u * q[1].y) + v * ((1 - u) * q[3].y + u * q[2].y) - y;
      final a = (1 - v) * (q[1].x - q[0].x) + v * (q[2].x - q[3].x);
      final b = (1 - u) * (q[3].x - q[0].x) + u * (q[2].x - q[1].x);
      final c = (1 - v) * (q[1].y - q[0].y) + v * (q[2].y - q[3].y);
      final d = (1 - u) * (q[3].y - q[0].y) + u * (q[2].y - q[1].y);
      final det = a * d - b * c;
      u -= (px * d - py * b) / det;
      v -= (py * a - px * c) / det;
    }
    return u < 0 || v < 0 || u > 1 || v > 1 ? null : (u, v);
  }

  for (var y = 0; y < _h; y++) {
    for (var x = 0; x < _w; x++) {
      var r = desk + 6 * sin(y / 23 + sin(x / 140)), g = r * .96, b = r * .9;
      if (clutter && x > 780 && y < 300) r = g = b = 20;
      if (clutter && (x - 90) * (x - 90) + (y - 1130) * (y - 1130) < 4900) {
        r = 190;
        g = b = 40;
      }
      final p = uv(x.toDouble(), y.toDouble());
      if (p != null) {
        final (u, v) = p;
        r = paper.toDouble();
        g = r * .985;
        b = r * .94;
        final line = (v * 40).floor(), inLine = v * 40 - line;
        if (u > .1 && u < .9 - .2 * ((line * 7) % 3) / 3 && line > 3 && line < 34 && line % 6 != 5 && inLine < .4) {
          if ((u * 90).floor() % 7 != 6) r = g = b = 45;
        }
        if (u > .1 && u < .25 && v > .03 && v < .09) {
          r = 30;
          g = 80;
          b = 180;
        }
        if (table && u > .08 && u < .92 && v > .3 && v < .7) {
          final eu = min((u - .08).abs(), (u - .92).abs()), ev = min((v - .3).abs(), (v - .7).abs());
          if (eu < .006 || ev < .005) r = g = b = 10;
        }
      }
      final light = 1 - shadow * (x / _w), i = (y * _w + x) * 4, n = (rnd.nextDouble() - .5) * 2 * grain;
      out[i] = (r * light + n).clamp(0, 255).toInt();
      out[i + 1] = (g * light + n).clamp(0, 255).toInt();
      out[i + 2] = (b * light + n).clamp(0, 255).toInt();
      out[i + 3] = 255;
    }
  }
  return out;
}

const _straight = [Point(.18, .12), Point(.82, .14), Point(.88, .86), Point(.12, .88)];
const _turned = [Point(.35, .08), Point(.93, .3), Point(.66, .9), Point(.08, .68)];

Quad? _find(Uint8List rgba, [int side = photoDetectSide]) => detectSheet(shrinkRgba(rgba, _w, _h, maxSide: side));

/// Pasta para olhar as imagens à mão: flutter test --dart-define=SCAN_OUT=pasta
const _out = String.fromEnvironment('SCAN_OUT');

void _dump(String name, RgbImage im) {
  if (_out.isNotEmpty) File('$_out/$name.jpg').writeAsBytesSync(encodeJpeg(im));
}

void main() {
  final cases = {
    'mesa escura': (_photo(sheet: _straight), _straight),
    'folha girada': (_photo(sheet: _turned, desk: 100), _turned),
    'mesa clara': (_photo(sheet: _straight, desk: 208, paper: 232, grain: 5), _straight),
    'sombra forte': (_photo(sheet: _straight, desk: 110, shadow: .6), _straight),
    'tabela dentro da folha': (_photo(sheet: _straight, table: true, desk: 150), _straight),
    'objetos em volta': (_photo(sheet: _straight, clutter: true), _straight),
    'folha escura em mesa clara': (_photo(sheet: _straight, desk: 225, paper: 120), _straight),
  };
  for (final MapEntry(key: name, value: (photo, truth)) in cases.entries) {
    test('acha a folha: $name', () {
      final q = _find(photo);
      expect(q, isNotNull);
      expect(quadShift(q!, truth), lessThan(.012), reason: '$q');
      final live = _find(photo, liveDetectSide);
      expect(live, isNotNull, reason: 'ao vivo');
      expect(quadShift(live!, truth), lessThan(.025), reason: 'ao vivo $live');
      final page = flattenSheet(photo, _w, _h, q);
      _dump(name, page);
    });
  }

  test('sem folha não inventa', () {
    expect(_find(_photo()), isNull);
    expect(_find(_photo(clutter: true)), isNull);
    expect(_find(_photo(grain: 40)), isNull);
  });

  test('gira o plano de brilho da câmera', () {
    final y = Uint8List.fromList([for (var i = 0; i < 60 * 80; i++) i % 60 < 30 && i ~/ 60 < 40 ? 255 : 0]);
    // Claro em cima à esquerda; um quarto de volta horário leva para cima à direita.
    final g = shrinkLuma(y, 60, 80, 60, turns: 1);
    expect((g.width, g.height), (80, 60));
    expect(g.pixels[5 * 80 + 75], 255);
    expect(g.pixels[5 * 80 + 5], 0);
  });

  test('proporção certa mesmo com a folha fotografada de lado', () {
    // Folha w × h vista por uma lente de 26 mm, inclinada e girada.
    Quad seen(double w, double h, double tilt, double pan, {double f = .75}) {
      Point<double> at(double x, double y) {
        final x1 = x * cos(pan) - y * sin(pan), y1 = x * sin(pan) + y * cos(pan);
        final z = 3.2 + y1 * sin(tilt);
        return Point(.5 + x1 / z * f * _h / _w, .5 + y1 * cos(tilt) / z * f);
      }

      return [at(-w / 2, -h / 2), at(w / 2, -h / 2), at(w / 2, h / 2), at(-w / 2, h / 2)];
    }

    for (final tilt in [0.0, .3, .6, .9, 1.05]) {
      for (final pan in [0.0, .2, -.4]) {
        for (final (w, h) in [(1.0, sqrt2), (sqrt2, 1.0), (1.0, 1.0), (.6, 1.8)]) {
          final (pw, ph) = sheetSize(seen(w, h, tilt, pan), _w, _h, 2400);
          expect(pw / ph / (w / h), closeTo(1, .03), reason: '$w×$h, inclinação $tilt, giro $pan');
        }
      }
    }
    // Lente um pouco diferente da suposta: erro pequeno, e A4 continua A4.
    final (pw, ph) = sheetSize(seen(1, sqrt2, .5, 0, f: .82), _w, _h, 2400);
    expect(ph / pw, closeTo(sqrt2, .01));
  });

  test('endireita, gira e respeita o tamanho máximo', () {
    final photo = cases['mesa escura']!.$1;
    final page = flattenSheet(photo, _w, _h, _straight);
    final side = flattenSheet(photo, _w, _h, _straight, turns: 1, maxSide: 300);
    expect(max(side.width, side.height), 300);
    expect(side.width, greaterThan(side.height));
    // O logotipo azul fica em cima à esquerda; girado, em cima à direita.
    int blue(RgbImage im, double u, double v) {
      final i = ((v * im.height).toInt() * im.width + (u * im.width).toInt()) * 3;
      return im.pixels[i + 2] - im.pixels[i];
    }

    expect(blue(page, .17, .06), greaterThan(80));
    expect(blue(side, .94, .17), greaterThan(80));
  });

  test('filtro Documento: papel branco mesmo com sombra, tinta escura e cor preservada', () {
    for (final f in ScanFilter.values) {
      final page = flattenSheet(cases['sombra forte']!.$1, _w, _h, _straight);
      applyFilter(page, f);
      _dump('filtro ${f.name}', page);
      int at(double u, double v, int c) =>
          page.pixels[((v * page.height).toInt() * page.width + (u * page.width).toInt()) * 3 + c];
      if (f == ScanFilter.original) continue;
      for (final u in [.04, .5, .96]) {
        expect(at(u, .95, 0), greaterThan(225), reason: '${f.name} em $u');
      }
      if (f == ScanFilter.blackWhite) expect(at(.17, .06, 0), 0, reason: 'figura cheia');
      if (f == ScanFilter.document) expect(at(.17, .06, 2) - at(.17, .06, 0), greaterThan(80));
    }
  });

  test('quadriláteros que não dão para endireitar', () {
    expect(usableQuad(fullQuad), isTrue);
    expect(usableQuad(const [Point(0, 0), Point(1, 1), Point(1, 0), Point(0, 1)]), isFalse);
    expect(usableQuad(const [Point(0, 0), Point(1, 0), Point(.2, .2), Point(0, 1)]), isFalse);
  });

  test('o JPEG sai do tamanho certo', () {
    final page = flattenSheet(cases['mesa escura']!.$1, _w, _h, _straight, maxSide: 400);
    final back = img.decodeJpg(encodeJpeg(page))!;
    expect((back.width, back.height), (page.width, page.height));
  });
}
