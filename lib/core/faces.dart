import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'photo_ai.dart';

/// Um rosto: a caixa (da testa ao queixo) e os olhos, em pontos da foto.
typedef Face = ({ui.Rect box, ui.Offset leftEye, ui.Offset rightEye, double score});

const _side = 640; // entrada do YuNet
const _sure = .6;

/// Lê a saída do YuNet: para cada tamanho de passo, as notas, as caixas e os pontos do rosto. [scale]: pontos da foto
/// por ponto da entrada; [at]: onde a entrada começa na foto.
List<Face> readFaces(Map<String, List<num>> out, {double scale = 1, ui.Offset at = ui.Offset.zero}) {
  final found = <Face>[];
  for (final step in const [8, 16, 32]) {
    final cls = out['cls_$step']!, obj = out['obj_$step']!, box = out['bbox_$step']!, kps = out['kps_$step']!;
    final n = _side ~/ step;
    for (var i = 0; i < n * n; i++) {
      final score = sqrt(cls[i].clamp(0, 1) * obj[i].clamp(0, 1));
      if (score < _sure) continue;
      final col = i % n, row = i ~/ n;
      ui.Offset place(num x, num y) => ui.Offset((col + x) * step * scale, (row + y) * step * scale) + at;
      found.add((
        box: ui.Rect.fromCenter(
          center: place(box[i * 4], box[i * 4 + 1]),
          width: exp(box[i * 4 + 2]) * step * scale,
          height: exp(box[i * 4 + 3]) * step * scale,
        ),
        leftEye: place(kps[i * 10], kps[i * 10 + 1]),
        rightEye: place(kps[i * 10 + 2], kps[i * 10 + 3]),
        score: score,
      ));
    }
  }
  return found;
}

/// Fica só a melhor de cada rosto achado mais de uma vez, da esquerda para a direita. [first] vale mais que [more]:
/// são os achados na foto inteira; num pedaço dela o rosto pode ter sido cortado, e a caixa cobriria só metade.
List<Face> onePerFace(List<Face> first, [List<Face> more = const []]) {
  int best(Face a, Face b) => b.score.compareTo(a.score);
  final sorted = [
        ...[...first]..sort(best),
        ...[...more]..sort(best),
      ],
      out = <Face>[];
  double area(ui.Rect r) => max(0, r.width) * max(0, r.height);
  for (final f in sorted) {
    final again = out.any((o) {
      final both = o.box.intersect(f.box);
      if (both.width <= 0 || both.height <= 0) return false;
      final a = area(both), least = min(area(o.box), area(f.box));
      return a / (area(o.box) + area(f.box) - a) > .3 || a / least > .7; // o segundo: um pedaço do mesmo rosto
    });
    if (!again) out.add(f);
  }
  return out..sort((a, b) => a.box.left.compareTo(b.box.left));
}

/// Azul, verde e vermelho em canais separados, sem normalizar: é assim que o YuNet foi treinado.
Float32List faceInput(Uint8List rgba) {
  final n = rgba.length ~/ 4, out = Float32List(n * 3);
  for (var i = 0; i < n; i++) {
    out[i] = rgba[i * 4 + 2].toDouble();
    out[n + i] = rgba[i * 4 + 1].toDouble();
    out[2 * n + i] = rgba[i * 4].toDouble();
  }
  return out;
}

/// Os pedaços da foto a procurar: ela inteira e, nas grandes, quatro partes que se sobrepõem, para achar também os
/// rostos pequenos de uma foto de grupo.
List<ui.Rect> facePasses(double w, double h) => [
  ui.Rect.fromLTWH(0, 0, w, h),
  if (max(w, h) >= 1200)
    for (final (x, y) in const [(0.0, 0.0), (.4, 0.0), (0.0, .4), (.4, .4)])
      ui.Rect.fromLTWH(w * x, h * y, w * .6, h * .6),
];

/// Acha os rostos de [photo]. O modelo já precisa estar baixado ([PhotoModel.faces]).
Future<List<Face>> findFaces(ui.Image photo) async {
  final passes = facePasses(photo.width.toDouble(), photo.height.toDouble());
  final whole = <Face>[], parts = <Face>[];
  await PhotoModel.faces.use((infer) async {
    for (final (i, area) in passes.indexed) {
      final k = _side / area.longestSide;
      final small = await renderImage(_side, _side, (c, all) {
        c
          ..drawColor(const ui.Color(0xFF000000), ui.BlendMode.src)
          ..drawImageRect(
            photo,
            area,
            ui.Offset.zero & area.size * k,
            ui.Paint()..filterQuality = ui.FilterQuality.medium,
          );
      });
      final rgba = (await small.toByteData())!.buffer.asUint8List();
      small.dispose();
      final out = await infer({
        'input': (faceInput(rgba), [1, 3, _side, _side]),
      });
      (i == 0 ? whole : parts).addAll(readFaces(out, scale: 1 / k, at: area.topLeft));
    }
  });
  return onePerFace(whole, parts);
}

/// O que cobrir para esconder [f]: a caixa do modelo vai da testa ao queixo; as folgas pegam cabelo e orelhas.
ui.Rect faceCover(Face f) => ui.Rect.fromLTRB(
  f.box.left - f.box.width * .14,
  f.box.top - f.box.height * .16,
  f.box.right + f.box.width * .14,
  f.box.bottom + f.box.height * .08,
);
