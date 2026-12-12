import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Junta quadros JPEG/PNG num GIF animado que repete sem parar. Roda num isolate (é pesado).
Uint8List framesToGif(List<Uint8List> frames, {required int fps}) {
  final enc = img.GifEncoder(delay: (100 / fps).round(), repeat: 0, samplingFactor: 10);
  for (final bytes in frames) {
    final frame = img.decodeImage(bytes);
    if (frame != null) enc.addFrame(frame);
  }
  final out = enc.finish();
  if (out == null) throw const FormatException('Nenhum quadro válido para o GIF');
  return out;
}
