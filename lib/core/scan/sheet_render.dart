import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'sheet_detect.dart';

// Endireita a folha (correção de perspectiva) e limpa a imagem. Dart puro, para rodar num isolate.

enum ScanFilter { document, original, gray, blackWhite }

/// Lado maior da página pronta: ~290 dpi numa folha A4.
const scanMaxSide = 2400;

class RgbImage {
  RgbImage(this.width, this.height) : pixels = Uint8List(width * height * 3);
  final int width, height;
  final Uint8List pixels;
}

/// Largura ÷ altura da folha de verdade. Fotografada de lado, a folha aparece achatada; a perspectiva dos cantos diz o
/// quanto (Zhang e He, "Whiteboard scanning"), com a lente no centro da foto.
double sheetAspect(Quad q, int width, int height) {
  final long = max(width, height).toDouble();
  List<double> at(int i) => [(q[i].x - .5) * width / long, (q[i].y - .5) * height / long, 1];
  List<double> cross(List<double> a, List<double> b) => [
    a[1] * b[2] - a[2] * b[1],
    a[2] * b[0] - a[0] * b[2],
    a[0] * b[1] - a[1] * b[0],
  ];
  double dot(List<double> a, List<double> b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  final m1 = at(0), m2 = at(1), m3 = at(3), m4 = at(2), c14 = cross(m1, m4);
  final k2 = dot(c14, m3) / dot(cross(m2, m4), m3), k3 = dot(c14, m2) / dot(cross(m3, m4), m2);
  final n2 = [for (var i = 0; i < 3; i++) k2 * m2[i] - m1[i]], n3 = [for (var i = 0; i < 3; i++) k3 * m3[i] - m1[i]];
  // Distância focal pela própria foto quando os dois pares de lados convergem bem; senão a típica de celular (26 mm).
  var f2 = .75 * .75;
  if (n2[2].abs() > .12 && n3[2].abs() > .12) {
    final own = -(n2[0] * n3[0] + n2[1] * n3[1]) / (n2[2] * n3[2]);
    if (own > .45 * .45 && own < 2) f2 = own;
  }
  double side(List<double> n) => (n[0] * n[0] + n[1] * n[1]) / f2 + n[2] * n[2];
  final r = sqrt(side(n2) / side(n3));
  return r.isFinite ? r.clamp(.1, 10) : 1;
}

/// Tamanho da página: a proporção real da folha (A4 quando está perto disso), sem jogar fora pontos da foto.
(int, int) sheetSize(Quad q, int width, int height, int maxSide) {
  double len(int a, int b) => Point(q[a].x * width, q[a].y * height).distanceTo(Point(q[b].x * width, q[b].y * height));
  var r = sheetAspect(q, width, height);
  final long = max(r, 1 / r);
  if (long > 1.35 && long < 1.48) r = r < 1 ? 1 / sqrt2 : sqrt2;
  var w = max(len(0, 1), len(3, 2)), h = max(len(0, 3), len(1, 2));
  w > h * r ? h = w / r : w = h * r;
  final k = min(1.0, maxSide / max(w, h));
  return (max(1, (w * k).round()), max(1, (h * k).round()));
}

/// Recorta [quad] de uma foto RGBA e devolve a folha de frente, girada [turns] quartos de volta (horário).
RgbImage flattenSheet(Uint8List rgba, int width, int height, Quad quad, {int turns = 0, int maxSide = scanMaxSide}) {
  final q = [for (var i = 0; i < 4; i++) quad[(i - turns) % 4]];
  final (w, h) = sheetSize(q, width, height, maxSide);
  final out = RgbImage(w, h), dst = out.pixels;
  // Quadrado unitário -> quadrilátero (Heckbert).
  final x = [for (final p in q) p.x * (width - 1)], y = [for (final p in q) p.y * (height - 1)];
  final dx1 = x[1] - x[2], dx2 = x[3] - x[2], sx = x[0] - x[1] + x[2] - x[3];
  final dy1 = y[1] - y[2], dy2 = y[3] - y[2], sy = y[0] - y[1] + y[2] - y[3];
  final den = dx1 * dy2 - dx2 * dy1;
  final g = (sx * dy2 - dx2 * sy) / den, k = (dx1 * sy - sx * dy1) / den;
  final a = x[1] - x[0] + g * x[1], b = x[3] - x[0] + k * x[3];
  final d = y[1] - y[0] + g * y[1], e = y[3] - y[0] + k * y[3];
  var o = 0;
  for (var j = 0; j < h; j++) {
    final v = (j + .5) / h;
    for (var i = 0; i < w; i++) {
      final u = (i + .5) / w, z = g * u + k * v + 1;
      final px = ((a * u + b * v + x[0]) / z).clamp(0.0, width - 1.001);
      final py = ((d * u + e * v + y[0]) / z).clamp(0.0, height - 1.001);
      final x0 = px.toInt(), y0 = py.toInt();
      final fx = ((px - x0) * 256).toInt(), fy = ((py - y0) * 256).toInt();
      final p = (y0 * width + x0) * 4, right = width > 1 ? 4 : 0, below = height > 1 ? width * 4 : 0;
      final k00 = (256 - fx) * (256 - fy), k10 = fx * (256 - fy), k01 = (256 - fx) * fy, k11 = fx * fy;
      for (var c = 0; c < 3; c++) {
        dst[o++] =
            (rgba[p + c] * k00 +
                rgba[p + right + c] * k10 +
                rgba[p + below + c] * k01 +
                rgba[p + below + right + c] * k11) >>
            16;
      }
    }
  }
  return out;
}

/// Aplica [filter] em cima da própria imagem.
void applyFilter(RgbImage im, ScanFilter filter) {
  switch (filter) {
    case ScanFilter.original:
      return;
    case ScanFilter.document:
      _whiten(im);
    case ScanFilter.gray:
      _whiten(im, soft: true);
      _toGray(im);
    case ScanFilter.blackWhite:
      _whiten(im, soft: true);
      _toGray(im);
      _threshold(im);
  }
}

void _toGray(RgbImage im) {
  final p = im.pixels;
  for (var i = 0; i < p.length; i += 3) {
    p[i] = p[i + 1] = p[i + 2] = (p[i] * 77 + p[i + 1] * 150 + p[i + 2] * 29) >> 8;
  }
}

/// Divide a imagem pela cor do papel em volta: some com sombra e tom amarelado sem perder as cores da tinta.
void _whiten(RgbImage im, {bool soft = false}) {
  final w = im.width, h = im.height, p = im.pixels;
  final cell = max(8, max(w, h) ~/ 40), gw = (w / cell).ceil(), gh = (h / cell).ceil();
  final curve = Uint8List(256);
  final black = soft ? .06 : .14, white = soft ? .97 : .9;
  for (var i = 0; i < 256; i++) {
    curve[i] = (((i / 255 - black) / (white - black)).clamp(0.0, 1.0) * 255).round();
  }
  final paper = [for (var c = 0; c < 3; c++) _paperLevel(im, c, cell, gw, gh)];
  final cols = [for (var x = 0; x < w; x++) ((x + .5) / cell - .5).clamp(0.0, gw - 1.0)];
  for (var y = 0; y < h; y++) {
    final gy = ((y + .5) / cell - .5).clamp(0.0, gh - 1.0), y0 = gy.toInt(), y1 = min(gh - 1, y0 + 1), fy = gy - y0;
    for (var x = 0; x < w; x++) {
      final gx = cols[x], x0 = gx.toInt(), x1 = min(gw - 1, x0 + 1), fx = gx - x0;
      final i = (y * w + x) * 3;
      for (var c = 0; c < 3; c++) {
        final g = paper[c];
        final top = g[y0 * gw + x0] * (1 - fx) + g[y0 * gw + x1] * fx;
        final low = g[y1 * gw + x0] * (1 - fx) + g[y1 * gw + x1] * fx;
        p[i + c] = curve[min(255, p[i + c] * 255 ~/ (top * (1 - fy) + low * fy))];
      }
    }
  }
}

/// Brilho do papel (canal [c]) numa grade: o tom claro de cada célula, sem cair dentro de figuras escuras.
Float32List _paperLevel(RgbImage im, int c, int cell, int gw, int gh) {
  final w = im.width, h = im.height, p = im.pixels;
  var g = Float32List(gw * gh);
  final hist = Int32List(256), step = max(1, cell ~/ 16);
  for (var cy = 0; cy < gh; cy++) {
    for (var cx = 0; cx < gw; cx++) {
      hist.fillRange(0, 256, 0);
      var n = 0;
      for (var y = cy * cell; y < min(h, (cy + 1) * cell); y += step) {
        for (var x = cx * cell; x < min(w, (cx + 1) * cell); x += step) {
          hist[p[(y * w + x) * 3 + c]]++;
          n++;
        }
      }
      var left = max(1, n ~/ 5), v = 255;
      while (v > 0 && (left -= hist[v]) > 0) {
        v--;
      }
      g[cy * gw + cx] = v.toDouble();
    }
  }
  final sorted = [...g]..sort();
  final floor = max(24.0, sorted[sorted.length * 9 ~/ 10] * .45);
  Float32List pass(double Function(double, double) join, {bool mean = false}) {
    final out = Float32List(gw * gh);
    for (var y = 0; y < gh; y++) {
      for (var x = 0; x < gw; x++) {
        var v = 0.0, n = 0;
        for (var yy = max(0, y - 1); yy <= min(gh - 1, y + 1); yy++) {
          for (var xx = max(0, x - 1); xx <= min(gw - 1, x + 1); xx++) {
            v = join(v, g[yy * gw + xx]);
            n++;
          }
        }
        out[y * gw + x] = mean ? v / n : v;
      }
    }
    return out;
  }

  for (var i = 0; i < 2; i++) {
    g = pass(max);
  }
  for (var i = 0; i < 2; i++) {
    g = pass((a, b) => a + b, mean: true);
  }
  for (var i = 0; i < g.length; i++) {
    g[i] = max(floor, g[i]);
  }
  return g;
}

/// Preto e branco pela média da vizinhança (imagem integral), com uma faixa curta de cinza para a letra não serrilhar.
void _threshold(RgbImage im) {
  final w = im.width, h = im.height, p = im.pixels, r = max(6, max(w, h) ~/ 50);
  final sum = Float64List((w + 1) * (h + 1));
  for (var y = 0; y < h; y++) {
    var row = 0.0;
    for (var x = 0; x < w; x++) {
      row += p[(y * w + x) * 3];
      sum[(y + 1) * (w + 1) + x + 1] = sum[y * (w + 1) + x + 1] + row;
    }
  }
  for (var y = 0; y < h; y++) {
    final y0 = max(0, y - r), y1 = min(h, y + r + 1);
    for (var x = 0; x < w; x++) {
      final x0 = max(0, x - r), x1 = min(w, x + r + 1);
      final s = sum[y1 * (w + 1) + x1] - sum[y0 * (w + 1) + x1] - sum[y1 * (w + 1) + x0] + sum[y0 * (w + 1) + x0];
      final mean = s / ((y1 - y0) * (x1 - x0)), i = (y * w + x) * 3;
      // Bem mais escuro que o papel é tinta, mesmo no meio de uma figura cheia (senão só o contorno ficaria preto).
      final v = p[i] < 105 ? 0.0 : ((p[i] / mean - .8) / .1).clamp(0.0, 1.0);
      p[i] = p[i + 1] = p[i + 2] = (v * 255).round();
    }
  }
}

Uint8List encodeJpeg(RgbImage im, {int quality = 90}) => img.encodeJpg(
  img.Image.fromBytes(width: im.width, height: im.height, bytes: im.pixels.buffer, numChannels: 3),
  quality: quality,
);
