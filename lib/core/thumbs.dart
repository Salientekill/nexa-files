import 'dart:io';

import 'package:flutter/services.dart';

import 'file_kinds.dart';

const _channel = MethodChannel('nexa/apps');
const _maxEntries = 400;

// Último usado vai para o fim; o mais antigo sai quando passa do limite.
final _cache = <String, Future<Uint8List?>>{};

/// Tipos com miniatura gerada pelo Android (vídeo, capa de música, ícone de APK).
bool hasMediaThumb(String path) {
  if (!Platform.isAndroid) return false; // shortcut: no Windows ficam os ícones; daria para usar o fvp/shell do Windows
  final kind = FileKind.ofFile(path);
  return kind == FileKind.video || kind == FileKind.audio || extensionOf(path) == 'apk';
}

Future<Uint8List?> mediaThumb(String path, int px) {
  // Tamanho na chave: a capa grande do player não pode reaproveitar a miniatura pequena da lista.
  final key = px > 256 ? '$path@big' : path;
  final hit = _cache.remove(key);
  if (hit != null) return _cache[key] = hit;
  final kind = extensionOf(path) == 'apk' ? 'apk' : FileKind.of(path).name;
  final f = _channel
      .invokeMethod<Uint8List>('thumb', {'path': path, 'kind': kind, 'size': px.clamp(96, 512)})
      .catchError((Object e) {
        // Descartada porque a fila andou (item saiu da tela): esquece, para pedir de novo se voltar.
        if (e is PlatformException && e.code == 'thumb_dropped') _cache.remove(key);
        return null;
      });
  _cache[key] = f;
  if (_cache.length > _maxEntries) _cache.remove(_cache.keys.first);
  return f;
}

/// A miniatura de uma foto HEIC, já na posição certa. null: o Android não tem como dar. Quando a fila anda antes, pede
/// de novo: quem espera ainda está na tela.
Future<Uint8List?> photoThumbBytes(String path, int px) async {
  for (var i = 0; i < 4; i++) {
    try {
      return await _channel.invokeMethod<Uint8List>('thumb', {
        'path': path,
        'kind': 'photo',
        'size': px.clamp(96, 1024),
      });
    } on PlatformException catch (e) {
      if (e.code != 'thumb_dropped') return null;
    }
  }
  return null;
}

/// O arquivo mudou por dentro (capa nova): pede a miniatura de novo.
void forgetThumb(String path) {
  _cache
    ..remove(path)
    ..remove('$path@big');
}

final _lengths = <String, Future<Duration?>>{};

/// Duração do vídeo, para as grades. Só no Android; null se não der para ler.
Future<Duration?> videoLength(String path) {
  if (!Platform.isAndroid) return Future.value();
  if (_lengths.length > _maxEntries) _lengths.remove(_lengths.keys.first);
  return _lengths[path] ??= _channel
      .invokeMethod<int>('videoLength', {'path': path})
      .then((ms) => ms == null ? null : Duration(milliseconds: ms))
      .catchError((Object _) => null);
}

/// Quadro do vídeo perto de [at], para a prévia ao arrastar a barra. Só no Android; null se falhar.
Future<Uint8List?> videoFrameAt(String path, Duration at, {int px = 240}) async {
  if (!Platform.isAndroid) return null; // shortcut: Windows/Linux sem prévia; daria com um 2º player do fvp
  try {
    return await _channel.invokeMethod<Uint8List>('frameAt', {'path': path, 'ms': at.inMilliseconds, 'size': px});
  } on PlatformException {
    return null;
  }
}
