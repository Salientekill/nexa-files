import 'dart:math';
import 'dart:ui' as ui;

/// Um modelo de montagem: onde fica cada foto, de 0 a 1 na largura e na altura.
typedef CollageModel = List<ui.Rect>;

const collageMin = 2, collageMax = 9;

/// Uma fileira (ou coluna) de pedaços, cada um uma foto (`1`) ou outra divisão.
class _Split {
  const _Split(this.parts, {this.down = false, this.weights});
  final List<_Split?> parts; // null = uma foto
  final bool down;
  final List<double>? weights;

  void place(ui.Rect area, List<ui.Rect> out) {
    final w = weights ?? List.filled(parts.length, 1.0), sum = w.reduce((a, b) => a + b);
    var at = down ? area.top : area.left;
    for (final (i, p) in parts.indexed) {
      final size = (down ? area.height : area.width) * w[i] / sum;
      final box = down
          ? ui.Rect.fromLTWH(area.left, at, area.width, size)
          : ui.Rect.fromLTWH(at, area.top, size, area.height);
      p == null ? out.add(box) : p.place(box, out);
      at += size;
    }
  }
}

_Split _row(int n) => _Split(List.filled(n, null));
_Split _col(int n) => _Split(List.filled(n, null), down: true);

/// Fileiras de cima para baixo, cada uma com tantas fotos.
_Split _rows(List<int> counts, [List<double>? weights]) =>
    _Split([for (final n in counts) n == 1 ? null : _row(n)], down: true, weights: weights);

/// Colunas da esquerda para a direita, cada uma com tantas fotos.
_Split _cols(List<int> counts, [List<double>? weights]) =>
    _Split([for (final n in counts) n == 1 ? null : _col(n)], weights: weights);

final _splits = <int, List<_Split>>{
  2: [
    _cols([1, 1]),
    _rows([1, 1]),
    _cols([1, 1], [2, 1]),
    _rows([1, 1], [2, 1]),
  ],
  3: [
    _cols([1, 2], [3, 2]),
    _rows([1, 2], [3, 2]),
    _rows([1, 1, 1]),
    _cols([1, 1, 1]),
    _cols([2, 1], [2, 3]),
  ],
  4: [
    _rows([2, 2]),
    _Split(
      [
        _cols([1, 2], [7, 5]),
        null,
      ],
      down: true,
      weights: [2, 1],
    ),
    _rows([1, 1, 1, 1]),
    _rows([1, 3], [2, 1]),
    _cols([1, 3], [2, 1]),
    _cols([1, 1, 1, 1]),
  ],
  5: [
    _rows([2, 3], [3, 2]),
    _rows([1, 4], [3, 1]),
    _cols([1, 4], [2, 1]),
    _cols([2, 3]),
    _rows([2, 1, 2]),
  ],
  6: [
    _rows([3, 3]),
    _rows([2, 2, 2]),
    _rows([1, 2, 3], [3, 2, 2]),
    _cols([1, 5], [3, 1]),
    _cols([2, 1, 3]),
  ],
  7: [
    _rows([2, 3, 2]),
    _rows([1, 3, 3], [2, 1, 1]),
    _cols([2, 3, 2]),
    _rows([3, 1, 3], [1, 2, 1]),
  ],
  8: [
    _rows([2, 2, 2, 2]),
    _rows([3, 2, 3]),
    _cols([2, 4, 2]),
    _rows([1, 3, 4], [3, 2, 2]),
    _rows([4, 4]),
  ],
  9: [
    _rows([3, 3, 3]),
    _rows([2, 3, 4]),
    _cols([2, 5, 2]),
    _rows([1, 4, 4], [2, 1, 1]),
    _cols([3, 3, 3], [2, 1, 1]),
  ],
};

/// Os modelos para [count] fotos.
final collageModels = <int, List<CollageModel>>{
  for (final MapEntry(key: n, value: list) in _splits.entries)
    n: [
      for (final s in list)
        () {
          final out = <ui.Rect>[];
          s.place(const ui.Rect.fromLTRB(0, 0, 1, 1), out);
          assert(out.length == n);
          return out;
        }(),
    ],
};

enum CollageShape {
  square(1),
  status(9 / 16),
  free(null);

  const CollageShape(this.ratio);
  final double? ratio; // largura ÷ altura
}

/// A proporção que menos corta as fotos neste modelo.
double bestRatio(CollageModel model, List<double> photoRatios) {
  var best = 1.0, least = double.infinity;
  for (var r = .5; r <= 2.001; r += .05) {
    var cut = 0.0;
    for (final (i, c) in model.indexed) {
      cut += log(photoRatios[i] / (c.width / c.height * r)).abs() * c.width * c.height;
    }
    if (cut < least - 1e-9) (best, least) = (r, cut);
  }
  return best;
}

/// Como a foto aparece na janela dela: ampliação (1 = só o que precisa para cobrir) e o ponto do meio, de 0 a 1.
class CollagePhoto {
  CollagePhoto(this.path);
  final String path;
  double zoom = 1, x = .5, y = .5;

  void reset() {
    zoom = 1;
    x = y = .5;
  }

  /// O pedaço da foto de [photo] pontos que cobre uma janela de [cell], sem passar da borda.
  ui.Rect source(ui.Size photo, ui.Size cell) {
    final k = max(cell.width / photo.width, cell.height / photo.height) * zoom;
    final w = min(photo.width, cell.width / k), h = min(photo.height, cell.height / k);
    final left = (x * photo.width - w / 2).clamp(0.0, photo.width - w);
    final top = (y * photo.height - h / 2).clamp(0.0, photo.height - h);
    return ui.Rect.fromLTWH(left, top, w, h);
  }

  /// Arrasta a foto [by] pontos da tela dentro da janela.
  void pan(ui.Offset by, ui.Size photo, ui.Size cell) {
    final now = source(photo, cell), k = cell.width / now.width;
    final next = now.shift(ui.Offset(-by.dx / k, -by.dy / k));
    x = next.center.dx.clamp(now.width / 2, max(now.width / 2, photo.width - now.width / 2)) / photo.width;
    y = next.center.dy.clamp(now.height / 2, max(now.height / 2, photo.height - now.height / 2)) / photo.height;
  }
}

/// As janelas do modelo em [size], já com as bordas de [gap] por fora e entre elas.
List<ui.Rect> collageCells(CollageModel model, ui.Size size, double gap) {
  final w = size.width - gap, h = size.height - gap;
  return [for (final c in model) ui.Rect.fromLTRB(gap + c.left * w, gap + c.top * h, c.right * w, c.bottom * h)];
}

/// Desenha a montagem inteira; é o mesmo desenho na tela e no arquivo. [images] null: ainda abrindo.
void paintCollage(
  ui.Canvas canvas,
  ui.Size size, {
  required CollageModel model,
  required List<CollagePhoto> photos,
  required List<ui.Image?> images,
  required double gap,
  required double radius,
  required ui.Color back,
}) {
  canvas.drawRect(ui.Offset.zero & size, ui.Paint()..color = back);
  for (final (i, cell) in collageCells(model, size, gap).indexed) {
    final image = images[i], box = ui.RRect.fromRectAndRadius(cell, ui.Radius.circular(radius));
    if (image == null) {
      canvas.drawRRect(box, ui.Paint()..color = const ui.Color(0x33808080));
      continue;
    }
    canvas
      ..save()
      ..clipRRect(box)
      ..drawImageRect(
        image,
        photos[i].source(ui.Size(image.width.toDouble(), image.height.toDouble()), cell.size),
        cell,
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      )
      ..restore();
  }
}
