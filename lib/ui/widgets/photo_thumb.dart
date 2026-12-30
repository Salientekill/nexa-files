import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/file_kinds.dart';
import '../../core/heic.dart';
import '../../core/thumbs.dart';

/// A miniatura de uma foto com [px] pontos de largura. Rolagem leve mesmo com fotos de 50 MP.
ImageProvider photoThumb(String path, int px) => heicSupported && heicExts.contains(extensionOf(path))
    ? _HeicThumb(path, px)
    : ResizeImage(FileImage(File(path)), width: max(1, px));

/// HEIC no Android: o Flutter abre a foto inteira e segura a tela por uns 0,2 s cada uma. O Android tem a miniatura
/// pronta dentro do arquivo e a lê em outra thread.
@immutable
class _HeicThumb extends ImageProvider<_HeicThumb> {
  const _HeicThumb(this.path, this.px);
  final String path;
  final int px;

  @override
  Future<_HeicThumb> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_HeicThumb key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1, debugLabel: path);

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final bytes = await photoThumbBytes(path, px);
    if (bytes != null) return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    // Android antigo ou arquivo sem miniatura: abre a foto.
    final buffer = await ui.ImmutableBuffer.fromFilePath(path);
    return decode(buffer, getTargetSize: (w, h) => ui.TargetImageSize(width: min(w, px)));
  }

  @override
  bool operator ==(Object other) => other is _HeicThumb && other.path == path && other.px == px;
  @override
  int get hashCode => Object.hash(path, px);
}
