import 'dart:math';
import 'dart:ui' as ui;

/// Papel da impressão de fotos, em milímetros, em pé.
enum PrintPaper {
  a4(210, 297),
  photo(102, 152), // o 4 × 6 polegadas, que é o 10 × 15 das impressoras
  letter(216, 279);

  const PrintPaper(this.width, this.height);
  final int width, height;
}

const printPerSheet = [1, 2, 4, 9];
const _dpi = 240; // dali para cima o papel não mostra diferença, e a folha A4 pesa o dobro na memória

int _px(num mm) => (mm / 25.4 * _dpi).round();

/// Uma folha em pontos e o lugar de cada foto nela.
typedef PrintSheet = ({int width, int height, List<ui.Rect> cells});

/// [per] fotos por folha, com margem para a impressora e um vão entre elas. Uma foto sozinha no papel de foto vai de
/// ponta a ponta. A folha está sempre em pé; duas fotos ficam uma sobre a outra.
PrintSheet printSheet(PrintPaper paper, int per) {
  final edge = paper == PrintPaper.photo ? (per == 1 ? 0 : 4) : 10, gap = per == 1 ? 0 : 4;
  final cols = per <= 2 ? 1 : sqrt(per).round(), rows = per ~/ cols;
  final w = (paper.width - 2 * edge - (cols - 1) * gap) / cols, h = (paper.height - 2 * edge - (rows - 1) * gap) / rows;
  return (
    width: _px(paper.width),
    height: _px(paper.height),
    cells: [
      for (var r = 0; r < rows; r++)
        for (var c = 0; c < cols; c++)
          ui.Rect.fromLTWH(
            _px(edge + c * (w + gap)).toDouble(),
            _px(edge + r * (h + gap)).toDouble(),
            _px(w).toDouble(),
            _px(h).toDouble(),
          ),
    ],
  );
}

/// As fotos de cada folha. Uma foto só enche a folha com cópias dela.
List<List<T>> printPages<T>(List<T> photos, int per) => photos.length == 1
    ? [List.filled(per, photos.single)]
    : [for (var i = 0; i < photos.length; i += per) photos.sublist(i, min(i + per, photos.length))];

/// [photo] em [cell], deitada quando assim ela aproveita melhor o papel. [fill]: enche o lugar e corta as bordas; senão
/// ela aparece inteira, com sobra branca.
void paintPrint(ui.Canvas c, ui.Rect cell, ui.Image photo, {required bool fill}) {
  final turn = photo.width != photo.height && (photo.width > photo.height) != (cell.width > cell.height);
  final w = photo.width.toDouble(), h = photo.height.toDouble();
  final bw = turn ? cell.height : cell.width, bh = turn ? cell.width : cell.height;
  final k = fill ? max(bw / w, bh / h) : min(bw / w, bh / h);
  c
    ..save()
    ..clipRect(cell)
    ..translate(cell.center.dx, cell.center.dy);
  if (turn) c.rotate(-pi / 2);
  c
    ..drawImageRect(
      photo,
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Rect.fromCenter(center: ui.Offset.zero, width: w * k, height: h * k),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    )
    ..restore();
}
