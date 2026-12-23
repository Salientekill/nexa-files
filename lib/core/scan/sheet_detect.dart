import 'dart:math';
import 'dart:typed_data';

// Acha a folha de papel numa foto, sem rede e sem modelo: contornos (Sobel), retas (Hough) e o melhor
// quadrilátero entre elas. Trabalha numa cópia pequena em cinza; os cantos saem de 0 a 1.

/// Cantos em fração da imagem, na ordem: cima-esquerda, cima-direita, baixo-direita, baixo-esquerda.
typedef Quad = List<Point<double>>;

/// Lado maior da cópia usada para detectar: ao vivo e na foto já tirada.
const liveDetectSide = 200, photoDetectSide = 400;

const Quad fullQuad = [Point(0, 0), Point(1, 0), Point(1, 1), Point(0, 1)];

class GrayImage {
  const GrayImage(this.pixels, this.width, this.height);
  final Uint8List pixels;
  final int width, height;
}

/// Reduz um plano de brilho (Y da câmera) para no máximo [maxSide], com média de área, e gira [turns] quartos de
/// volta no sentido horário (a imagem da câmera vem deitada).
GrayImage shrinkLuma(
  Uint8List y,
  int width,
  int height,
  int rowStride, {
  int maxSide = liveDetectSide,
  int turns = 0,
}) => _turn(_shrink(width, height, maxSide, (x, row) => y[row * rowStride + x]), turns);

GrayImage shrinkRgba(Uint8List rgba, int width, int height, {int maxSide = photoDetectSide}) =>
    _shrink(width, height, maxSide, (x, y) {
      final i = (y * width + x) * 4;
      return (rgba[i] * 77 + rgba[i + 1] * 150 + rgba[i + 2] * 29) >> 8;
    });

GrayImage _shrink(int width, int height, int maxSide, int Function(int x, int y) at) {
  final k = max(1.0, max(width, height) / maxSide);
  final w = max(1, (width / k).floor()), h = max(1, (height / k).floor());
  final out = Uint8List(w * h);
  // Em fotos grandes basta uma amostra a cada poucos pixels do bloco.
  final step = max(1, k ~/ 4);
  for (var y = 0; y < h; y++) {
    final y0 = (y * k).floor(), y1 = max(y0 + 1, min(height, ((y + 1) * k).floor()));
    for (var x = 0; x < w; x++) {
      final x0 = (x * k).floor(), x1 = max(x0 + 1, min(width, ((x + 1) * k).floor()));
      var sum = 0, n = 0;
      for (var sy = y0; sy < y1; sy += step) {
        for (var sx = x0; sx < x1; sx += step) {
          sum += at(sx, sy);
          n++;
        }
      }
      out[y * w + x] = sum ~/ n;
    }
  }
  return GrayImage(out, w, h);
}

GrayImage _turn(GrayImage g, int turns) {
  final t = turns % 4, w = g.width, h = g.height;
  if (t == 0) return g;
  final out = Uint8List(w * h), ow = t == 2 ? w : h;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final (ox, oy) = switch (t) {
        1 => (h - 1 - y, x),
        2 => (w - 1 - x, h - 1 - y),
        _ => (y, w - 1 - x),
      };
      out[oy * ow + ox] = g.pixels[y * w + x];
    }
  }
  return GrayImage(out, ow, t == 2 ? h : w);
}

/// Reta x·cos + y·sen = rho.
class _Line {
  _Line(double angle, this.rho) : c = cos(angle), s = sin(angle);
  _Line.normal(this.c, this.s, this.rho);
  final double c, s, rho;

  Point<double>? cross(_Line o) {
    final d = c * o.s - s * o.c;
    if (d.abs() < 1e-6) return null;
    return Point((rho * o.s - o.rho * s) / d, (c * o.rho - o.c * rho) / d);
  }
}

/// Os cantos da folha em [image], ou null se nada convence.
Quad? detectSheet(GrayImage image) => _Detector(image).run();

class _Detector {
  _Detector(GrayImage g) : w = g.width, h = g.height, px = _blur(g);

  final int w, h;
  final Uint8List px;
  late final Float32List mag = Float32List(w * h), nx = Float32List(w * h), ny = Float32List(w * h);
  late double thr;

  static Uint8List _blur(GrayImage g) {
    final w = g.width, h = g.height, src = g.pixels;
    final mid = Uint16List(w * h), out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        mid[i] = src[x > 0 ? i - 1 : i] + 2 * src[i] + src[x < w - 1 ? i + 1 : i];
      }
    }
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        out[i] = (mid[y > 0 ? i - w : i] + 2 * mid[i] + mid[y < h - 1 ? i + w : i] + 8) >> 4;
      }
    }
    return out;
  }

  Quad? run() {
    if (w < 40 || h < 40) return null;
    _edges();
    final lines = _lines();
    var best = 0.0;
    List<Point<double>>? quad;
    // Pares quase paralelos; dois pares quase perpendiculares formam um candidato.
    final pairs = <(_Line, _Line)>[
      for (var i = 0; i < lines.length; i++)
        for (var j = i + 1; j < lines.length; j++)
          if ((lines[i].c * lines[j].c + lines[i].s * lines[j].s).abs() > .82) (lines[i], lines[j]),
    ];
    for (var i = 0; i < pairs.length; i++) {
      final (a, b) = pairs[i];
      for (var j = i + 1; j < pairs.length; j++) {
        final (c, d) = pairs[j];
        if ((a.c * c.c + a.s * c.s).abs() > .6 || (b.c * d.c + b.s * d.s).abs() > .6) continue;
        final q = _corners(a, b, c, d);
        if (q == null) continue;
        final s = _score(q, best);
        if (s > best) {
          best = s;
          quad = q;
        }
      }
    }
    if (quad == null || best < .16) return null;
    return [for (final p in _refine(quad)) Point((p.x / w).clamp(0.0, 1.0), (p.y / h).clamp(0.0, 1.0))];
  }

  void _edges() {
    final hist = List.filled(256, 0);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        final a = px[i - w - 1], b = px[i - w], c = px[i - w + 1], d = px[i - 1];
        final e = px[i + 1], f = px[i + w - 1], g = px[i + w], k = px[i + w + 1];
        final gx = (c + 2 * e + k - a - 2 * d - f) / 4, gy = (f + 2 * g + k - a - 2 * b - c) / 4;
        final m = sqrt(gx * gx + gy * gy);
        mag[i] = m;
        if (m > 0) {
          nx[i] = gx / m;
          ny[i] = gy / m;
        }
        hist[min(255, m.round())]++;
      }
    }
    // Limite relativo à foto: folha clara em mesa clara tem contorno fraco, mas ainda acima do ruído.
    var left = ((w - 2) * (h - 2) * .15).round(), v = 255;
    while (v > 0 && (left -= hist[v]) > 0) {
      v--;
    }
    thr = v.toDouble().clamp(3, 14);
  }

  List<_Line> _lines() {
    const bins = 120;
    final diag = sqrt(w * w + h * h), half = diag.ceil(), rhos = half * 2 + 1;
    final cosT = [for (var t = 0; t < bins; t++) cos(t * pi / bins)];
    final sinT = [for (var t = 0; t < bins; t++) sin(t * pi / bins)];
    final acc = Float32List(bins * rhos);
    final cap = thr * 3;
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        if (mag[i] < thr) continue;
        // Só vota perto da direção do próprio contorno: rápido e com picos limpos.
        final t0 = (atan2(ny[i], nx[i]) / pi * bins).round();
        final vote = min(mag[i], cap);
        for (var dt = -3; dt <= 3; dt++) {
          final t = (t0 + dt) % bins;
          final r = (x * cosT[t] + y * sinT[t]).round() + half;
          acc[t * rhos + r] += vote;
          acc[t * rhos + max(0, r - 1)] += vote * .5;
          acc[t * rhos + min(rhos - 1, r + 1)] += vote * .5;
        }
      }
    }
    final out = <_Line>[];
    final gapR = max(3, (diag * .025).round());
    var first = 0.0;
    while (out.length < 18) {
      var at = 0;
      var top = 0.0;
      for (var i = 0; i < acc.length; i++) {
        if (acc[i] > top) {
          top = acc[i];
          at = i;
        }
      }
      if (out.isEmpty) first = top;
      if (top == 0 || top < first * .12) break;
      final t = at ~/ rhos, r = at % rhos;
      out.add(_Line(t * pi / bins, (r - half).toDouble()));
      for (var dt = -5; dt <= 5; dt++) {
        // Passando de 0° ou 180° a mesma reta troca o sinal de rho.
        final wraps = t + dt < 0 || t + dt >= bins;
        final tt = (t + dt) % bins, rr = wraps ? 2 * half - r : r;
        for (var k = max(0, rr - gapR); k <= min(rhos - 1, rr + gapR); k++) {
          acc[tt * rhos + k] = 0;
        }
      }
    }
    return out;
  }

  List<Point<double>>? _corners(_Line a, _Line b, _Line c, _Line d) {
    final p = [a.cross(c), c.cross(b), b.cross(d), d.cross(a)];
    final mx = w * .03, my = h * .03;
    for (final q in p) {
      if (q == null || q.x < -mx || q.y < -my || q.x > w - 1 + mx || q.y > h - 1 + my) return null;
    }
    final q = orderCorners([for (final v in p) v!]);
    if (quadArea(q) < w * h * .1) return null;
    for (var i = 0; i < 4; i++) {
      final u = q[(i + 3) % 4] - q[i], v = q[(i + 1) % 4] - q[i];
      final m = u.magnitude * v.magnitude;
      if (m < 100 || (u.x * v.x + u.y * v.y).abs() / m > .72) return null; // ângulo fora de ~44° a 136°
    }
    return q;
  }

  /// Quanto do contorno é contorno de verdade (e forte), com vantagem para folhas grandes. Os quatro lados precisam
  /// concordar: a folha é mais clara (ou mais escura) que a mesa em toda a volta; um vão de porta ou uma tabela não é.
  double _score(List<Point<double>> q, double best) {
    const n = 40;
    final area = quadArea(q) / (w * h), size = pow(area, .4).toDouble();
    if (size <= best) return 0;
    final cx = (q[0].x + q[1].x + q[2].x + q[3].x) / 4, cy = (q[0].y + q[1].y + q[2].y + q[3].y) / 4;
    var total = 0.0, strong = 0.0, worst = 1.0, brighter = 0, darker = 0;
    final off = max(w, h) * .02;
    final level = List.filled(4, 0.0); // brilho médio logo para dentro de cada lado
    for (var i = 0; i < 4; i++) {
      final a = q[i], b = q[(i + 1) % 4], len = a.distanceTo(b);
      var ux = -(b.y - a.y) / len, uy = (b.x - a.x) / len;
      if (ux * (cx - a.x) + uy * (cy - a.y) < 0) {
        ux = -ux;
        uy = -uy;
      }
      var hit = 0;
      for (var k = 0; k < n; k++) {
        final t = (k + .5) / n, x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t;
        var top = 0.0;
        for (var o = -1; o <= 1; o++) {
          final i2 = _at(x + ux * o, y + uy * o);
          if (i2 >= 0 && mag[i2] >= thr * .7 && (nx[i2] * ux + ny[i2] * uy).abs() > .9) top = max(top, mag[i2]);
        }
        if (top > 0) {
          hit++;
          strong += min(1, top / (thr * 4));
        }
        final inside = _at(x + ux * off, y + uy * off), outside = _at(x - ux * off, y - uy * off);
        if (inside >= 0) level[i] += px[inside] / n;
        if (inside >= 0 && outside >= 0) {
          if (px[inside] > px[outside] + 2) brighter++;
          if (px[inside] < px[outside] - 2) darker++;
        }
      }
      total += hit / n;
      worst = min(worst, hit / n);
    }
    final mean = total / 4;
    final agree = max(brighter, darker * .9) / (4 * n);
    if (worst < .45 || mean < .65 || agree < .62) return 0;
    final edge = mean * sqrt(worst) * (.4 + .6 * strong / (4 * n)) * agree * agree * size;
    return edge <= best ? 0 : edge * _fill(q, level) * _shape(q);
  }

  /// Quanto do miolo tem o tom do papel visto junto às bordas (a sombra pode mudar de um lado ao outro): duas folhas
  /// com um pedaço de mesa no meio não são uma folha.
  double _fill(List<Point<double>> q, List<double> level) {
    const n = 14;
    var ok = 0;
    for (var j = 0; j < n; j++) {
      final v = (j + .5) / n;
      for (var i = 0; i < n; i++) {
        final u = (i + .5) / n;
        final p = (q[0] * (1 - u) + q[1] * u) * (1 - v) + (q[3] * (1 - u) + q[2] * u) * v;
        final want = (level[0] * (1 - v) + level[2] * v + level[3] * (1 - u) + level[1] * u) / 2;
        final at = _at(p.x, p.y);
        if (at >= 0 && px[at] > want * .72 && px[at] < want * 1.35) ok++;
      }
    }
    final part = ok / (n * n);
    return .25 + .75 * part * part;
  }

  /// Papel comum vai de quadrado a 1:2; recibo comprido ainda vale, tira muito fina não.
  static double _shape(List<Point<double>> q) {
    final a = q[0].distanceTo(q[1]) + q[2].distanceTo(q[3]), b = q[1].distanceTo(q[2]) + q[3].distanceTo(q[0]);
    final r = max(a, b) / max(1, min(a, b));
    return r < 2.2 ? 1 : max(0, 1 - (r - 2.2) / 2.8);
  }

  int _at(double x, double y) {
    final xi = x.round(), yi = y.round();
    return xi < 0 || yi < 0 || xi >= w || yi >= h ? -1 : yi * w + xi;
  }

  /// Encosta cada lado no contorno real (mínimos quadrados), para o canto não ficar preso à grade do Hough.
  List<Point<double>> _refine(List<Point<double>> q) {
    final sides = <_Line>[];
    for (var i = 0; i < 4; i++) {
      final a = q[i], b = q[(i + 1) % 4], len = a.distanceTo(b);
      final ux = -(b.y - a.y) / len, uy = (b.x - a.x) / len;
      final pts = <(double, double, double)>[];
      for (var k = 0; k < 60; k++) {
        final t = .06 + .88 * k / 59, x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t;
        var top = thr * .7, off = double.nan;
        for (var o = -3.0; o <= 3; o += .5) {
          final i2 = _at(x + ux * o, y + uy * o);
          if (i2 >= 0 && mag[i2] > top && (nx[i2] * ux + ny[i2] * uy).abs() > .9) {
            top = mag[i2];
            off = o;
          }
        }
        if (!off.isNaN) pts.add((x + ux * off, y + uy * off, min(top, thr * 3)));
      }
      sides.add(pts.length < 12 ? _Line.normal(ux, uy, a.x * ux + a.y * uy) : _fit(pts));
    }
    final out = <Point<double>>[];
    for (var i = 0; i < 4; i++) {
      final p = sides[(i + 3) % 4].cross(sides[i]);
      if (p == null || p.distanceTo(q[i]) > max(w, h) * .03) return q;
      out.add(p);
    }
    return out;
  }

  static _Line _fit(List<(double, double, double)> pts) {
    var use = pts;
    late _Line line;
    for (var round = 0; round < 2; round++) {
      var m = 0.0, mx = 0.0, my = 0.0;
      for (final (x, y, k) in use) {
        m += k;
        mx += x * k;
        my += y * k;
      }
      mx /= m;
      my /= m;
      var xx = 0.0, xy = 0.0, yy = 0.0;
      for (final (x, y, k) in use) {
        xx += (x - mx) * (x - mx) * k;
        xy += (x - mx) * (y - my) * k;
        yy += (y - my) * (y - my) * k;
      }
      final dir = atan2(2 * xy, xx - yy) / 2, c = -sin(dir), s = cos(dir);
      line = _Line.normal(c, s, mx * c + my * s);
      final near = [
        for (final p in pts)
          if ((p.$1 * c + p.$2 * s - line.rho).abs() < 1.2) p,
      ];
      if (near.length < 12) break;
      use = near;
    }
    return line;
  }
}

double quadArea(List<Point<double>> q) {
  var s = 0.0;
  for (var i = 0; i < 4; i++) {
    final a = q[i], b = q[(i + 1) % 4];
    s += a.x * b.y - b.x * a.y;
  }
  return s.abs() / 2;
}

/// Sentido horário a partir do canto de cima à esquerda.
List<Point<double>> orderCorners(List<Point<double>> p) {
  final cx = p.fold(0.0, (s, v) => s + v.x) / 4, cy = p.fold(0.0, (s, v) => s + v.y) / 4;
  final q = [...p]..sort((a, b) => atan2(a.y - cy, a.x - cx).compareTo(atan2(b.y - cy, b.x - cx)));
  var first = 0;
  for (var i = 1; i < 4; i++) {
    if (q[i].x + q[i].y < q[first].x + q[first].y) first = i;
  }
  return [for (var i = 0; i < 4; i++) q[(first + i) % 4]];
}

/// Entra um fio para dentro: sem isto sobra uma linha da mesa na borda da página.
Quad insetQuad(Quad q, [double by = .006]) {
  final c = Point(q.fold(0.0, (s, p) => s + p.x) / 4, q.fold(0.0, (s, p) => s + p.y) / 4);
  return [for (final p in q) p + (c - p) * by];
}

/// Convexo e sem lados colados: serve para endireitar?
bool usableQuad(Quad q) {
  if (quadArea(q) < .005) return false;
  for (var i = 0; i < 4; i++) {
    final a = q[i], b = q[(i + 1) % 4], c = q[(i + 2) % 4];
    if ((b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x) <= 0) return false;
  }
  return true;
}

/// Maior deslocamento de um canto entre [a] e [b], em fração da imagem.
double quadShift(Quad a, Quad b) {
  var m = 0.0;
  for (var i = 0; i < 4; i++) {
    m = max(m, a[i].distanceTo(b[i]));
  }
  return m;
}
