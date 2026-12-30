import 'dart:math';
import 'dart:ui' as ui;

import 'photo_ai.dart' show renderImage;

enum HideStyle { squares, blur, emoji }

/// Um lugar da foto a esconder. [free]: riscado com o dedo (placa, documento), em vez de um rosto.
class HiddenSpot {
  HiddenSpot(this.box, {this.free = false});
  final ui.Rect box;
  final bool free;
  bool hidden = true;
}

/// Um retrato bem pequeno da foto, de onde saem os quadradinhos e o desfoque: o detalhe se perde de verdade, e não
/// há como desfazer a partir do arquivo salvo.
Future<ui.Image> tinyCopy(ui.Image photo, ui.Rect box) {
  final n = box.shortestSide / 7; // sete quadradinhos no lado menor
  return renderImage(max(1, (box.width / n).round()), max(1, (box.height / n).round()), (c, all) {
    // De uma vez, a redução pularia pontos; o filtro médio usa as versões menores da imagem.
    c.drawImageRect(photo, box, all, ui.Paint()..filterQuality = ui.FilterQuality.medium);
  });
}

/// Cobre [spot] em [c], já nas medidas da foto. [tiny] é a de [tinyCopy].
void paintHidden(ui.Canvas c, HiddenSpot spot, ui.Image tiny, HideStyle style, int index) {
  final box = spot.box, shape = ui.RRect.fromRectAndRadius(box, ui.Radius.circular(box.shortestSide * .16));
  final from = ui.Offset.zero & ui.Size(tiny.width.toDouble(), tiny.height.toDouble());
  switch (style) {
    case HideStyle.squares:
    case HideStyle.emoji when spot.free: // um emoji esticado numa placa não cobriria tudo
      c
        ..save()
        ..clipRRect(shape)
        ..drawImageRect(tiny, from, box, ui.Paint()..filterQuality = ui.FilterQuality.none)
        ..restore();
    case HideStyle.blur:
      final s = box.shortestSide / 22;
      c
        ..save()
        ..clipRRect(shape)
        ..drawImageRect(
          tiny,
          from,
          box,
          ui.Paint()
            ..filterQuality = ui.FilterQuality.medium
            ..imageFilter = ui.ImageFilter.blur(sigmaX: s, sigmaY: s, tileMode: ui.TileMode.clamp),
        )
        ..restore();
    case HideStyle.emoji:
      _smile(c, box.center, box.longestSide * .56, index);
  }
}

/// Uma carinha desenhada aqui: a fonte de emoji muda de aparelho para aparelho e às vezes nem tem o desenho.
void _smile(ui.Canvas c, ui.Offset at, double r, int index) {
  final ink = ui.Paint()..color = const ui.Color(0xFF5B3A1E);
  ui.Paint line(double width) => ui.Paint()
    ..color = ink.color
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.round
    ..strokeWidth = r * width;
  ui.Rect round(double x, double y, double w, double h) =>
      ui.Rect.fromCenter(center: at + ui.Offset(x, y) * r, width: w * r, height: h * r);
  c.drawCircle(
    at,
    r,
    ui.Paint()
      ..shader = ui.Gradient.radial(at - ui.Offset(r * .3, r * .4), r * 1.5, const [
        ui.Color(0xFFFFE066),
        ui.Color(0xFFF5A623),
      ]),
  );
  final look = index % 4;
  // Olhos: abertos, óculos escuros, sorrindo ou uma piscada.
  switch (look) {
    case 1:
      c
        ..drawRRect(
          ui.RRect.fromRectAndRadius(round(-.36, -.18, .56, .38), ui.Radius.circular(r * .14)),
          ui.Paint()..color = const ui.Color(0xFF1F2937),
        )
        ..drawRRect(
          ui.RRect.fromRectAndRadius(round(.36, -.18, .56, .38), ui.Radius.circular(r * .14)),
          ui.Paint()..color = const ui.Color(0xFF1F2937),
        )
        ..drawLine(at + ui.Offset(-r * .9, -r * .28), at + ui.Offset(r * .9, -r * .28), line(.08));
    case 2:
      c
        ..drawArc(round(-.36, -.12, .36, .36), 3.34, 2.74, false, line(.09))
        ..drawArc(round(.36, -.12, .36, .36), 3.34, 2.74, false, line(.09));
    default:
      c.drawOval(round(-.34, -.2, .2, .32), ink);
      look == 3
          ? c.drawArc(round(.36, -.12, .36, .3), 3.34, 2.74, false, line(.09))
          : c.drawOval(round(.34, -.2, .2, .32), ink);
  }
  if (look == 0) {
    final mouth = round(0, .12, 1.1, 1.0);
    c
      ..drawArc(mouth, 0, 3.1416, true, ink)
      ..save()
      ..clipRect(ui.Rect.fromLTRB(mouth.left, mouth.center.dy, mouth.right, mouth.center.dy + r * .13))
      ..drawArc(mouth, 0, 3.1416, true, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
      ..restore();
  } else {
    c.drawArc(round(0, .1, 1.0, .9), .35, 2.44, false, line(.1));
  }
}
