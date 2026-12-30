import 'dart:math';
import 'dart:ui' as ui;

import 'faces.dart';

/// Tamanhos de foto de documento, em milímetros.
enum IdPhotoSize {
  s3x4(30, 40),
  s5x7(50, 70),
  s2x2(50.8, 50.8);

  const IdPhotoSize(this.width, this.height);
  final double width, height;

  double get ratio => width / height;
}

const _dpi = 300;
const idPhotoDpi = _dpi;
int _px(double mm) => (mm / 25.4 * _dpi).round();

/// O enquadramento pedido em documentos: a cabeça ocupa cerca de 70% da altura, com o rosto no meio.
/// Sem rosto, o meio da foto. Pode passar das laterais da foto (ali entra a cor do fundo), mas não de baixo dela:
/// o corpo pareceria cortado no ar.
ui.Rect idCrop(ui.Size photo, IdPhotoSize size, Face? face) {
  if (face == null) {
    final w = min(photo.width, photo.height * size.ratio), h = w / size.ratio;
    return ui.Rect.fromLTWH((photo.width - w) / 2, (photo.height - h) / 2, w, h);
  }
  // A caixa do rosto começa na testa: o cabelo sobe mais uns 30%.
  final top = face.box.top - face.box.height * .3, head = face.box.bottom - top;
  var h = head / .7, y = top - h * .1;
  if (y + h > photo.height) {
    h = max(head * 1.12, photo.height - y);
    y = min(y, photo.height - h);
  }
  final w = h * size.ratio;
  return ui.Rect.fromLTWH(face.box.center.dx - w / 2, y, w, h);
}

/// Onde vai cada foto na folha de 10 × 15 cm, em pontos de 300 por polegada.
typedef IdSheet = ({int width, int height, List<ui.Rect> photos});

/// Quantas couberem, com 2 mm entre elas para a tesoura e 4 mm até a borda, que muita impressora corta, na posição da
/// folha que rende mais.
IdSheet idSheet(IdPhotoSize size) {
  const gap = 2.0, edge = 4.0;
  IdSheet lay(double w, double h, double pw, double ph) {
    final cols = ((w - 2 * edge + gap) / (pw + gap)).floor(), rows = ((h - 2 * edge + gap) / (ph + gap)).floor();
    final left = (w - cols * pw - (cols - 1) * gap) / 2, top = (h - rows * ph - (rows - 1) * gap) / 2;
    return (
      width: _px(w),
      height: _px(h),
      photos: [
        for (var r = 0; r < rows; r++)
          for (var c = 0; c < cols; c++)
            ui.Rect.fromLTWH(
              _px(left + c * (pw + gap)).toDouble(),
              _px(top + r * (ph + gap)).toDouble(),
              _px(pw).toDouble(),
              _px(ph).toDouble(),
            ),
      ],
    );
  }

  final ways = [lay(150, 100, size.width, size.height), lay(100, 150, size.width, size.height)];
  return ways.reduce((a, b) => b.photos.length > a.photos.length ? b : a);
}

/// Pontos de uma foto sozinha.
({int width, int height}) idPixels(IdPhotoSize size) => (width: _px(size.width), height: _px(size.height));

/// A foto pronta: [back] por trás e [photo] (com ou sem o fundo) enquadrada em [crop]. [at]: onde [photo] começa na
/// foto original, quando é só um pedaço dela.
void paintIdPhoto(
  ui.Canvas c,
  ui.Rect to,
  ui.Image photo,
  ui.Rect crop,
  ui.Color back, {
  ui.Offset at = ui.Offset.zero,
}) {
  final k = to.width / crop.width;
  c
    ..save()
    ..clipRect(to)
    ..drawRect(to, ui.Paint()..color = back)
    ..translate(to.left, to.top)
    ..scale(k)
    ..translate(-crop.left, -crop.top)
    ..drawImage(photo, at, ui.Paint()..filterQuality = ui.FilterQuality.medium)
    ..restore();
}

/// A folha com as fotos e uma linha clara em volta de cada uma, para recortar.
void paintIdSheet(
  ui.Canvas c,
  IdSheet sheet,
  ui.Image photo,
  ui.Rect crop,
  ui.Color back, {
  ui.Offset at = ui.Offset.zero,
}) {
  c.drawRect(
    ui.Rect.fromLTWH(0, 0, sheet.width.toDouble(), sheet.height.toDouble()),
    ui.Paint()..color = const ui.Color(0xFFFFFFFF),
  );
  for (final r in sheet.photos) {
    paintIdPhoto(c, r, photo, crop, back, at: at);
    c.drawRect(
      r.inflate(.5),
      ui.Paint()
        ..color = const ui.Color(0xFFBDBDBD)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }
}
