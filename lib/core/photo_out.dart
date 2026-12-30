import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import 'fs.dart';

// O que as ferramentas de foto gravam: um JPEG novo, sem os dados da câmera (nem a miniatura antiga, que mostraria o
// que foi escondido).

/// [image] em JPEG. O transparente vira branco. [dpi]: o tamanho no papel, para imprimir na medida certa.
Future<Uint8List> encodeJpeg(ui.Image image, {int quality = 92, int? dpi}) async {
  final w = image.width, h = image.height;
  final rgba = (await image.toByteData())!.buffer.asUint8List();
  final data = TransferableTypedData.fromList([rgba]); // sem copiar dezenas de MB
  return Isolate.run(() {
    final px = data.materialize().asUint8List();
    for (var i = 3; i < px.length; i += 4) {
      final gap = 255 - px[i];
      if (gap == 0) continue;
      px[i - 3] += gap;
      px[i - 2] += gap;
      px[i - 1] += gap;
    }
    final out = img.encodeJpg(
      img.Image.fromBytes(width: w, height: h, bytes: px.buffer, numChannels: 4),
      quality: quality,
      chroma: quality >= 95 ? img.JpegChroma.yuv444 : img.JpegChroma.yuv420,
    );
    if (dpi != null) setJpegDpi(out, dpi);
    return out;
  });
}

/// Grava a densidade no cabeçalho JFIF, que o codificador deixa sem unidade.
void setJpegDpi(Uint8List b, int dpi) {
  if (b.length < 20 || b[2] != 0xFF || b[3] != 0xE0 || String.fromCharCodes(b, 6, 10) != 'JFIF') return;
  b
    ..[13] =
        1 // pontos por polegada
    ..[14] = dpi >> 8
    ..[15] = dpi & 255
    ..[16] = dpi >> 8
    ..[17] = dpi & 255;
}

/// Grava [bytes] em [dir] com o nome [name], sem trocar nada que já exista. Devolve o caminho.
Future<String> writePhoto(String dir, String name, Uint8List bytes, {DateTime? modified}) async {
  await Directory(dir).create(recursive: true);
  final path = await uniquePath(dir, name);
  await writeAtomic(path, bytes);
  if (modified != null) await File(path).setLastModified(modified).catchError((_) {});
  return path;
}
