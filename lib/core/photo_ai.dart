import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:path_provider/path_provider.dart';

import 'fs.dart';
import 'speech.dart' show SpeechEngine, SpeechWords;
import 'photo_text.dart' show TextEngine, stripHeight;
import 'update_check.dart' show downloadChecked;

// Edição de foto com IA rodando no próprio aparelho: a foto não sai dele. O motor e os modelos são baixados
// uma vez, só por quem usar o recurso.

/// Um arquivo do recurso, baixado só se a pessoa quiser usar.
class _Part {
  const _Part(this.name, this.url, this.sha256, this.size, {this.start});
  final String name, url, sha256;
  final int size; // do download
  final int? start; // onde começa dentro do pacote; null = o arquivo inteiro

  Future<File> get file async => File(joinPath((await _dir()).path, name));

  Future<bool> get ready async => (await file).exists(); // só ganha este nome depois de conferido

  Future<void> download(void Function(int done) onProgress, bool Function() cancelled) async {
    final target = await file;
    final tmp = File('${target.path}.part');
    await tmp.parent.create(recursive: true);
    await downloadChecked(
      Uri.parse(url),
      sha256,
      tmp,
      size: size,
      zipped: start == null ? null : (start: start!, length: size),
      onProgress: (done, _) => onProgress(done),
      cancelled: cancelled,
    );
    await tmp.rename(target.path);
  }
}

Future<Directory> _dir() async => Directory(joinPath((await getApplicationSupportDirectory()).path, 'ia'));

const _ort =
    'https://repo1.maven.org/maven2/com/microsoft/onnxruntime/onnxruntime-android/1.28.0/onnxruntime-android-1.28.0.aar';

/// O ONNX Runtime da Microsoft para Android, um por processador: 28 MB que não vêm no APK. No PC ele já vem no app.
const _engines = {
  Abi.androidArm64: _Part(
    'libonnxruntime.so',
    _ort,
    'f826d8efb03adf0a84f10e7ba408f9d4cd11b0a2ccd8d08aeb0f7451fb50cacc',
    10573089,
    start: 315942,
  ),
  Abi.androidArm: _Part(
    'libonnxruntime.so',
    _ort,
    '19e4ab7b9c374d9a3900a6382b2e4978267b8d4b874596c64c8bf49bb7560b47',
    9601871,
    start: 10920930,
  ),
  Abi.androidX64: _Part(
    'libonnxruntime.so',
    _ort,
    '8a31feb45126d981ffac430bd10bc66cfa1036e0864a9fbd80a94121f3085800',
    12461896,
    start: 33139879,
  ),
};

const _whisper = 'https://huggingface.co/onnx-community/whisper-base/resolve/27a07b4b52b3a4c5886134bb4320e93e1a4bbc7c';

bool _engineLoaded = false;

/// Quanto o recurso ocupa agora no aparelho.
Future<int> photoAiUsage() async {
  final dir = await _dir();
  if (!await dir.exists()) return 0;
  var total = 0;
  await for (final f in dir.list()) {
    if (f is File) total += await f.length();
  }
  return total;
}

Future<void> removePhotoAi() async {
  final dir = await _dir();
  if (await dir.exists()) await dir.delete(recursive: true);
}

enum PhotoModel {
  /// U²-Net-p (Apache-2.0), do projeto rembg.
  cutout([
    _Part(
      'cutout.onnx',
      'https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx',
      '309c8469258dda742793dce0ebea8e6dd393174f89934733ecc8b14c76f4ddd8',
      4574861,
    ),
  ]),

  /// MI-GAN (MIT), da Picsart AI Research.
  erase([
    _Part(
      'erase.onnx',
      'https://huggingface.co/andraniksargsyan/migan/resolve/406830d0fa60666da0071c342ad2fbc8f30c5c64/migan_pipeline_v2.onnx',
      '6f1f3530a1a2324b19752018ce756088b07973cda8d7d890034ace5c8a48c40b',
      28079181,
    ),
  ]),

  /// PP-OCRv5 (Apache-2.0), da PaddlePaddle: o primeiro acha as linhas, o segundo lê em alfabeto latino.
  text([
    _Part(
      'text-find.onnx',
      'https://huggingface.co/PaddlePaddle/PP-OCRv5_mobile_det_onnx/resolve/e6f4fa85f00e168c862bc462aebca69eef9b3d3d/inference.onnx',
      'a431985659dc921974177a95adcfbb90fd9e51989a5e04d70d0b75f597b6e61d',
      4826518,
    ),
    _Part(
      'text-read.onnx',
      'https://huggingface.co/PaddlePaddle/latin_PP-OCRv5_mobile_rec_onnx/resolve/89d3a50e2c27e2e7cceeab0e944c25c807d5db4f/inference.onnx',
      '7888113072263cb471b93f66dd5e2ad70548dc526fa1ace760d0d973dd121498',
      8042023,
    ),
  ]),

  /// YuNet (MIT), do OpenCV: acha rostos.
  faces([
    _Part(
      'faces.onnx',
      'https://huggingface.co/opencv/face_detection_yunet/resolve/3cc26e7f1014a5ee5d74a42acee58bafc9d0a310/face_detection_yunet_2023mar.onnx',
      '8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4',
      232589,
    ),
  ]),

  /// Whisper base (Apache-2.0), da OpenAI, em ONNX de 8 bits: ouve, escreve, e a lista de palavras.
  speech([
    _Part(
      'speech-hear.onnx',
      '$_whisper/onnx/encoder_model_int8.onnx',
      'ca6177401f86a2c6b4dc5f7fc02fbca680678906bd0c22f6d89f0b80f124253f',
      23201297,
    ),
    _Part(
      'speech-write.onnx',
      '$_whisper/onnx/decoder_model_merged_int8.onnx',
      'fa3ef9902734ce5ae6f9ef2bdb2ba9a6c4b5785b09f4f420ce036573dc9d090b',
      53693315,
    ),
    _Part(
      'speech-words.json',
      '$_whisper/tokenizer.json',
      '27fc476bfe7f17299480be2273fc0608e4d5a99aba2ab5dec5374b4482d1a566',
      2480466,
    ),
  ]);

  const PhotoModel(this._models);
  final List<_Part> _models;

  static Future<List<_Part>> _missing(List<PhotoModel> models) async => [
    for (final p in [?_engines[Abi.current()], for (final m in models) ...m._models])
      if (!await p.ready) p,
  ];

  /// Quanto falta baixar; zero = pronto para usar.
  Future<int> missing() => missingOf([this]);

  /// O mesmo, para vários de uma vez (o motor conta uma vez só).
  static Future<int> missingOf(List<PhotoModel> models) async =>
      (await _missing(models)).fold<int>(0, (n, p) => n + p.size);

  static Future<void> download(
    List<PhotoModel> models, {
    required void Function(double) onProgress,
    required bool Function() cancelled,
  }) async {
    final parts = await _missing(models), total = parts.fold<int>(0, (n, p) => n + p.size);
    var before = 0;
    for (final p in parts) {
      await p.download((done) => onProgress((before + done) / total), cancelled);
      before += p.size;
    }
  }

  Future<OrtSession> _open(_Part model, {OrtSessionOptions? options}) async {
    if (_engines.containsKey(Abi.current()) && !_engineLoaded) {
      // Pelo pacote do motor, e não pela tela: assim também funciona na leitura em segundo plano.
      await const MethodChannel('flutter_onnxruntime')
          .invokeMethod<void>('loadLibrary', {'path': (await _engines[Abi.current()]!.file).path});
      _engineLoaded = true;
    }
    return OnnxRuntime().createSession((await model.file).path, options: options);
  }

  Future<List<num>> _run(Map<String, (TypedData, List<int>)> inputs) async {
    final session = await _open(_models.single);
    try {
      return await _infer(session, inputs);
    } finally {
      await session.close();
    }
  }

  /// Deixa o modelo aberto enquanto [work] roda, para vários pedidos seguidos. Devolve todas as saídas, pelo nome.
  Future<T> use<T>(
    Future<T> Function(Future<Map<String, List<num>>> Function(Map<String, (TypedData, List<int>)> inputs) infer) work,
  ) async {
    final session = await _open(_models.single);
    try {
      return await work((inputs) => _inferAll(session, inputs));
    } finally {
      await session.close();
    }
  }

  static Future<List<num>> _infer(OrtSession session, Map<String, (TypedData, List<int>)> inputs) async =>
      (await _inferAll(session, inputs, only: session.outputNames.first)).values.first;

  static Future<Map<String, List<num>>> _inferAll(
    OrtSession session,
    Map<String, (TypedData, List<int>)> inputs, {
    String? only,
  }) async {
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
      return {
        for (final MapEntry(key: name, value: v) in out.entries)
          if (only == null || only == name) name: (await v.asFlattenedList()).cast<num>(),
      };
    } finally {
      for (final v in values) {
        await v.dispose();
      }
    }
  }
}

/// Abre os modelos de texto, já baixados. Ficam abertos entre uma linha e outra; quem abre fecha.
Future<TextEngine> openTextEngine() async {
  final [find, read] = PhotoModel.text._models;
  // Cada linha tem uma largura: com a reserva de memória do motor, ele guardaria um bloco para cada uma (passava de
  // 1 GB lendo a galeria). Medido em 26/12/2026: sem ela e com 2 linhas de trabalho, também fica mais rápido.
  final options = OrtSessionOptions(useArena: false, intraOpNumThreads: 2);
  final finder = await PhotoModel.text._open(find, options: options);
  try {
    return _OrtText(finder, await PhotoModel.text._open(read, options: options));
  } on Object {
    await finder.close();
    rethrow;
  }
}

class _OrtText implements TextEngine {
  _OrtText(this._find, this._read);
  final OrtSession _find, _read;

  Future<List<num>> _run(OrtSession s, Float32List input, int h, int w) => PhotoModel._infer(s, {
    s.inputNames.first: (input, [1, 3, h, w]),
  });

  @override
  Future<List<num>> detect(Float32List input, int h, int w) => _run(_find, input, h, w);
  @override
  Future<List<num>> read(Float32List input, int w) => _run(_read, input, stripHeight, w);

  @override
  Future<void> close() async {
    await _find.close();
    await _read.close();
  }
}

/// Abre o leitor de fala, já baixado. Quem abre fecha.
Future<(SpeechEngine, SpeechWords)> openSpeechEngine() async {
  final [hear, write, list] = PhotoModel.speech._models;
  final json = (await list.file).path;
  final words = await Isolate.run(() => SpeechWords.parse(File(json).readAsStringSync()));
  final options = OrtSessionOptions(intraOpNumThreads: min(4, max(2, Platform.numberOfProcessors ~/ 2)));
  final ear = await PhotoModel.speech._open(hear, options: options);
  try {
    return (_OrtSpeech(ear, await PhotoModel.speech._open(write, options: options)), words);
  } on Object {
    await ear.close();
    rethrow;
  }
}

class _OrtSpeech implements SpeechEngine {
  _OrtSpeech(this._ear, this._hand);
  final OrtSession _ear, _hand;

  @override
  Future<(int, List<int>)> read(Float32List mel, int language) async {
    final input = await OrtValue.fromList(mel, [1, 80, mel.length ~/ 80]);
    final Map<String, OrtValue> heard;
    try {
      heard = await _ear.run({_ear.inputNames.first: input});
    } finally {
      await input.dispose();
    }
    try {
      // Palavra a palavra no lado nativo: pelo canal seriam milhares de idas e voltas.
      final out = (await const MethodChannel('flutter_onnxruntime').invokeListMethod<int>('whisperDecode', {
        'sessionId': _hand.id,
        'heard': heard[_ear.outputNames.first]!.id,
        'language': language,
      }))!;
      return (out.first, out.sublist(1));
    } finally {
      for (final v in heard.values) {
        await v.dispose();
      }
    }
  }

  @override
  Future<void> close() async {
    await _ear.close();
    await _hand.close();
  }
}

const maxPhotoSide = 4096; // acima disso a memória não aguenta

Future<ui.Image> decodePhoto(String path, [int side = maxPhotoSide]) async {
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromFilePath(path),
    getTargetSize: (w, h) {
      final k = min(1.0, side / max(w, h));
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
  final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
  final descriptor = ui.ImageDescriptor.raw(buffer, width: w, height: h, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await descriptor.instantiateCodec();
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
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
