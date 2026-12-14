import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:path_provider/path_provider.dart';

import 'fs.dart';
import 'update_check.dart' show downloadChecked;

// Edição de foto com IA rodando no próprio aparelho: a foto não sai dele. Só o modelo é baixado, uma vez.

enum PhotoModel {
  /// U²-Net-p (Apache-2.0), do projeto rembg.
  cutout(
    'https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx',
    '309c8469258dda742793dce0ebea8e6dd393174f89934733ecc8b14c76f4ddd8',
    4574861,
  ),

  /// MI-GAN (MIT), da Picsart AI Research.
  erase(
    'https://huggingface.co/andraniksargsyan/migan/resolve/406830d0fa60666da0071c342ad2fbc8f30c5c64/migan_pipeline_v2.onnx',
    '6f1f3530a1a2324b19752018ce756088b07973cda8d7d890034ace5c8a48c40b',
    28079181,
  );

  const PhotoModel(this.url, this.sha256, this.size);
  final String url, sha256;
  final int size;

  Future<File> get _file async {
    final dir = Directory(joinPath((await getApplicationSupportDirectory()).path, 'modelos'));
    await dir.create(recursive: true);
    return File(joinPath(dir.path, '$name.onnx'));
  }

  /// Só vale inteiro: um download cortado é refeito.
  Future<bool> get ready async {
    final f = await _file;
    return await f.exists() && await f.length() == size;
  }

  Future<void> download({void Function(int, int)? onProgress, bool Function()? cancelled}) async =>
      downloadChecked(Uri.parse(url), sha256, await _file, size: size, onProgress: onProgress, cancelled: cancelled);

  Future<List<num>> _run(Map<String, (TypedData, List<int>)> inputs) async {
    final session = await OnnxRuntime().createSession((await _file).path);
    final values = <OrtValue>[];
    try {
      final named = <String, OrtValue>{};
      for (final MapEntry(key: name, value: (data, shape)) in inputs.entries) {
        final v = await OrtValue.fromList(data, shape);
        values.add(v);
        named[name] = v;
      }
      final out = await session.run(named);
      values.addAll(out.values);
      return (await out[session.outputNames.first]!.asFlattenedList()).cast<num>();
    } finally {
      for (final v in values) {
        await v.dispose();
      }
      await session.close();
    }
  }
}

Future<ui.Image> decodePhoto(String path, {int maxSide = 4096}) async {
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromFilePath(path),
    getTargetSize: (w, h) {
      final k = min(1.0, maxSide / max(w, h)); // acima disso a memória não aguenta
      return ui.TargetImageSize(width: max(1, (w * k).round()), height: max(1, (h * k).round()));
    },
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

Future<ui.Image> renderImage(int width, int height, void Function(ui.Canvas canvas, ui.Rect all) paint) async {
  final recorder = ui.PictureRecorder();
  final all = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  paint(ui.Canvas(recorder, all), all);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(width, height);
  } finally {
    picture.dispose();
  }
}

ui.Rect _rectOf(ui.Image i) => ui.Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());

final _smooth = ui.Paint()..filterQuality = ui.FilterQuality.medium;

Future<Uint8List> _rgba(ui.Image i) async => (await i.toByteData())!.buffer.asUint8List();

Future<ui.Image> _fromRgba(Uint8List rgba, int w, int h) async {
  final descriptor = ui.ImageDescriptor.raw(
    await ui.ImmutableBuffer.fromUint8List(rgba),
    width: w,
    height: h,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
    descriptor.dispose();
  }
}

const _side = 320; // entrada do U²-Net

/// Entrada do U²-Net: canais separados, normalizados como no treino.
Float32List cutoutInput(Uint8List rgba) {
  const mean = [.485, .456, .406], std = [.229, .224, .225];
  final n = rgba.length ~/ 4, out = Float32List(n * 3);
  var top = 1;
  for (var i = 0; i < rgba.length; i++) {
    if (i % 4 != 3 && rgba[i] > top) top = rgba[i];
  }
  for (var c = 0; c < 3; c++) {
    for (var i = 0; i < n; i++) {
      out[c * n + i] = (rgba[i * 4 + c] / top - mean[c]) / std[c];
    }
  }
  return out;
}

/// Máscara em RGBA (só a transparência importa). A curva firma o que ficou em dúvida, sem serrilhar a borda.
Uint8List cutoutMask(List<num> scores) {
  final lo = scores.reduce(min), span = max(scores.reduce(max) - lo, 1e-6);
  final out = Uint8List(scores.length * 4);
  for (final (i, s) in scores.indexed) {
    final t = (((s - lo) / span - .15) / .7).clamp(0.0, 1.0);
    out[i * 4 + 3] = (t * t * (3 - 2 * t) * 255).round();
  }
  return out;
}

/// [photo] sem o fundo (transparente).
Future<ui.Image> removeBackground(ui.Image photo) async {
  final small = await renderImage(
    _side,
    _side,
    (c, all) => c
      ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
      ..drawImageRect(photo, _rectOf(photo), all, _smooth),
  );
  final input = cutoutInput(await _rgba(small));
  small.dispose();
  final scores = await PhotoModel.cutout._run({
    'input.1': (input, [1, 3, _side, _side]),
  });
  final mask = await _fromRgba(cutoutMask(scores), _side, _side);
  try {
    return await renderImage(photo.width, photo.height, (c, all) {
      c
        ..drawImage(photo, ui.Offset.zero, ui.Paint())
        ..drawImageRect(
          mask,
          _rectOf(mask),
          all,
          ui.Paint()
            ..filterQuality = ui.FilterQuality.medium
            ..blendMode = ui.BlendMode.dstIn,
        );
    });
  } finally {
    mask.dispose();
  }
}

/// Parte da foto em volta do que será apagado: contexto para o modelo sem processar a foto toda.
ui.Rect eraseArea(ui.Rect marked, ui.Size photo) {
  final side = max(max(marked.width, marked.height) * 2, 512.0);
  double start(double center, double limit) => (center - side / 2).clamp(0, max(0, limit - side)).floorToDouble();
  final left = start(marked.center.dx, photo.width), top = start(marked.center.dy, photo.height);
  return ui.Rect.fromLTRB(left, top, min(left + side.ceil(), photo.width), min(top + side.ceil(), photo.height));
}

/// Apaga de [photo] o que [strokes] cobre, completando com o que está em volta. Null se nada foi marcado dentro dela.
Future<ui.Image?> eraseObject(ui.Image photo, ui.Path strokes, double width) async {
  final marked = strokes.getBounds().inflate(width / 2).intersect(_rectOf(photo));
  if (marked.isEmpty) return null;
  final area = eraseArea(marked, ui.Size(photo.width.toDouble(), photo.height.toDouble()));
  final scale = min(1.0, 1024 / area.longestSide);
  final w = max(1, (area.width * scale).round()), h = max(1, (area.height * scale).round());
  void draw(ui.Canvas c, ui.Rect all, ui.Color color, {double blur = 0}) {
    c
      ..save()
      ..scale(all.width / area.width, all.height / area.height)
      ..translate(-area.left, -area.top)
      ..drawPath(
        strokes,
        ui.Paint()
          ..color = color
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = ui.StrokeCap.round
          ..strokeJoin = ui.StrokeJoin.round
          ..maskFilter = blur > 0 ? ui.MaskFilter.blur(ui.BlurStyle.normal, blur) : null,
      )
      ..restore();
  }

  final piece = await renderImage(
    w,
    h,
    (c, all) => c
      ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
      ..drawImageRect(photo, area, all, _smooth),
  );
  final mask = await renderImage(w, h, (c, all) {
    c.drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src);
    draw(c, all, const ui.Color(0xFF000000));
  });
  final rgba = await _rgba(piece), marks = await _rgba(mask);
  piece.dispose();
  mask.dispose();
  final n = w * h, image = Uint8List(n * 3), known = Uint8List(n);
  for (var i = 0; i < n; i++) {
    for (var c = 0; c < 3; c++) {
      image[c * n + i] = rgba[i * 4 + c];
    }
    known[i] = marks[i * 4] > 250 ? 255 : 0; // 0 = completar
  }
  final result = await PhotoModel.erase._run({
    'image': (image, [1, 3, h, w]),
    'mask': (known, [1, 1, h, w]),
  });
  if (result.length != n * 3) throw const FormatException('o modelo devolveu outro tamanho');
  final out = Uint8List(n * 4);
  for (var i = 0; i < n; i++) {
    for (var c = 0; c < 3; c++) {
      out[i * 4 + c] = result[c * n + i].toInt() & 255;
    }
    out[i * 4 + 3] = 255;
  }
  final filled = await _fromRgba(out, w, h);
  try {
    // Só o que foi marcado muda; o resto da foto continua com todos os pixels originais.
    return await renderImage(photo.width, photo.height, (c, all) {
      c
        ..drawImage(photo, ui.Offset.zero, ui.Paint())
        ..clipRect(area)
        ..saveLayer(area, ui.Paint()..blendMode = ui.BlendMode.srcATop)
        ..translate(area.left, area.top);
      final local = ui.Offset.zero & area.size;
      draw(c, local, const ui.Color(0xFF000000), blur: 1);
      c
        ..drawImageRect(
          filled,
          _rectOf(filled),
          local,
          ui.Paint()
            ..filterQuality = ui.FilterQuality.medium
            ..blendMode = ui.BlendMode.srcIn,
        )
        ..restore();
    });
  } finally {
    filled.dispose();
  }
}
