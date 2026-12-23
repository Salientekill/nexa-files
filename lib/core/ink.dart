import 'dart:convert';
import 'dart:math';

// O traço da assinatura: pontos com espessura, sem unidade (a largura do desenho vale 1). O mesmo contorno é
// desenhado na tela e gravado no PDF, então o que se vê é o que sai, nítido em qualquer zoom.

class InkPoint {
  const InkPoint(this.x, this.y, this.r);
  final double x, y, r;
}

/// Ponto do dedo na tela, com o instante em milissegundos.
typedef RawPoint = ({double x, double y, double t});

/// Quem recebe o contorno: o Path do Flutter ou o caminho do PDF.
abstract interface class OutlineSink {
  void moveTo(double x, double y);
  void lineTo(double x, double y);
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3);
  void close();
}

class Ink {
  const Ink(this.strokes, this.height);

  final List<List<InkPoint>> strokes;

  /// Altura em relação à largura.
  final double height;

  /// Recorta o desenho ao que foi riscado. Null = nada riscado. [pen]: espessura média, em pontos da tela.
  static Ink? fromRaw(List<List<RawPoint>> raw, {double pen = 3.2}) {
    final strokes = live(raw, pen: pen).strokes;
    if (strokes.isEmpty) return null;
    var x0 = double.infinity, y0 = double.infinity, x1 = -double.infinity, y1 = -double.infinity;
    for (final p in strokes.expand((s) => s)) {
      x0 = min(x0, p.x - p.r);
      y0 = min(y0, p.y - p.r);
      x1 = max(x1, p.x + p.r);
      y1 = max(y1, p.y + p.r);
    }
    final w = max(x1 - x0, 1.0);
    return Ink([
      for (final s in strokes) [for (final p in s) InkPoint((p.x - x0) / w, (p.y - y0) / w, p.r / w)],
    ], (y1 - y0) / w);
  }

  /// O mesmo traço ainda sendo riscado, nas medidas da tela.
  static Ink live(List<List<RawPoint>> raw, {double pen = 3.2}) => Ink([
    for (final s in raw)
      if (s.isNotEmpty) _smooth(s, pen / 2),
  ], 1);

  /// Curva suave pelos pontos do dedo, mais fina onde ele correu, como uma caneta.
  static List<InkPoint> _smooth(List<RawPoint> s, double r) {
    if (s.length == 1) return [InkPoint(s.first.x, s.first.y, r * 1.3)];
    final pts = [s.first];
    for (final p in s.skip(1)) {
      if (_dist(pts.last, p) >= 1.5) pts.add(p);
    }
    if (pts.length == 1) return [InkPoint(s.first.x, s.first.y, r * 1.3)];
    final out = <InkPoint>[];
    var width = r;
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[max(0, i - 1)], b = pts[i], c = pts[i + 1], d = pts[min(pts.length - 1, i + 2)];
      final len = _dist(b, c), speed = len / max(1.0, c.t - b.t); // pontos da tela por ms
      final target = r * (1.25 - .7 * (speed / 2.2).clamp(0.0, 1.0));
      final steps = max(1, (len / 4).ceil());
      for (var k = 0; k < steps; k++) {
        final t = k / steps;
        width += (target - width) * .22;
        out.add(InkPoint(_spline(a.x, b.x, c.x, d.x, t), _spline(a.y, b.y, c.y, d.y, t), width));
      }
    }
    out.add(InkPoint(pts.last.x, pts.last.y, width * .8));
    return out;
  }

  static double _dist(RawPoint a, RawPoint b) => sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y));

  static double _spline(double a, double b, double c, double d, double t) =>
      .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t);

  /// Contorno cheio: trapézios que se encostam ao longo do traço, com um círculo só nas pontas e nas viradas
  /// fechadas. Tudo gira para o mesmo lado, para a regra "nonzero" juntar sem furos.
  void outline(OutlineSink to) {
    const k = .5522847498, sharp = .9; // cosseno de ~26 graus
    for (final s in strokes) {
      final n = s.length;
      // Direção de cada trecho; ponto repetido herda a anterior.
      final dirs = <(double, double)>[];
      for (var i = 0; i + 1 < n; i++) {
        final dx = s[i + 1].x - s[i].x, dy = s[i + 1].y - s[i].y, len = sqrt(dx * dx + dy * dy);
        dirs.add(len == 0 ? (dirs.lastOrNull ?? (1, 0)) : (dx / len, dy / len));
      }
      bool turns(int i) => i == 0 || i == n - 1 || dirs[i - 1].$1 * dirs[i].$1 + dirs[i - 1].$2 * dirs[i].$2 < sharp;
      for (var i = 0; i < n; i++) {
        if (turns(i)) {
          final p = s[i], r = p.r, c = r * k;
          to
            ..moveTo(p.x + r, p.y)
            ..cubicTo(p.x + r, p.y - c, p.x + c, p.y - r, p.x, p.y - r)
            ..cubicTo(p.x - c, p.y - r, p.x - r, p.y - c, p.x - r, p.y)
            ..cubicTo(p.x - r, p.y + c, p.x - c, p.y + r, p.x, p.y + r)
            ..cubicTo(p.x + c, p.y + r, p.x + r, p.y + c, p.x + r, p.y)
            ..close();
        }
        if (i + 1 == n) continue;
        // Numa curva suave a borda usa a média das duas direções: os trapézios vizinhos dividem o mesmo canto.
        (double, double) side(int at) {
          var (dx, dy) = dirs[i];
          if (!turns(at)) {
            dx = dirs[at - 1].$1 + dirs[at].$1;
            dy = dirs[at - 1].$2 + dirs[at].$2;
          }
          final len = sqrt(dx * dx + dy * dy) / s[at].r;
          return (-dy / len, dx / len);
        }

        final p = s[i], q = s[i + 1];
        final (ax, ay) = side(i);
        final (bx, by) = side(i + 1);
        to
          ..moveTo(p.x + ax, p.y + ay)
          ..lineTo(q.x + bx, q.y + by)
          ..lineTo(q.x - bx, q.y - by)
          ..lineTo(p.x - ax, p.y - ay)
          ..close();
      }
    }
  }

  Map<String, Object> toJson() => {
    'h': _short(height),
    's': [
      for (final s in strokes)
        [
          for (final p in s) ...[_short(p.x), _short(p.y), _short(p.r)],
        ],
    ],
  };

  static double _short(double v) => (v * 1e5).round() / 1e5;

  static Ink fromJson(Map<String, Object?> j) => Ink([
    for (final s in j['s']! as List)
      [
        for (var i = 0; i + 2 < (s as List).length; i += 3)
          InkPoint((s[i] as num).toDouble(), (s[i + 1] as num).toDouble(), (s[i + 2] as num).toDouble()),
      ],
  ], (j['h']! as num).toDouble());

  @override
  String toString() => jsonEncode(toJson());
}
