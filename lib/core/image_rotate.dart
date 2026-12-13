import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'file_kinds.dart';
import '../l10n/l10n.dart';

/// Formatos que o visualizador gira e grava de volta (o pacote image não codifica WebP/HEIC).
const rotatableExts = {'jpg', 'jpeg', 'png', 'bmp', 'gif'};

/// Gira [bytes] em [degrees] (múltiplo de 90) e codifica no formato de [ext].
/// A orientação EXIF é aplicada antes, para a foto não acabar girada duas vezes.
Uint8List rotateImageBytes(Uint8List bytes, String ext, int degrees) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw FormatException(currentL10n.coreImageUnreadable);
  final out = img.copyRotate(img.bakeOrientation(decoded), angle: degrees);
  return switch (ext) {
    'png' => img.encodePng(out),
    'bmp' => img.encodeBmp(out),
    'gif' => img.encodeGif(out),
    _ => img.encodeJpg(out, quality: 95),
  };
}

/// Gira o arquivo no lugar, num isolate. Grava num temporário e troca, para não corromper a foto se falhar.
Future<void> rotateImageFile(String path, int degrees) {
  final locale = appLocale; // o isolate começa sem o idioma do app
  return Isolate.run(() {
    appLocale = locale;
    final ext = extensionOf(path);
    final rotated = rotateImageBytes(File(path).readAsBytesSync(), ext, degrees);
    final tmp = File('$path.nexa-tmp');
    tmp.writeAsBytesSync(rotated, flush: true);
    tmp.renameSync(path);
  });
}
