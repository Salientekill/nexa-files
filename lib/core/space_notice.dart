import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('nexa/platform');

/// O aviso de espaço acabando (SpaceNotice.kt). Fora do Android nada acontece.
abstract final class SpaceNotice {
  static bool? _on;
  static (int, String)? _found;

  /// Chamado a cada desenho do app; só avisa o Android quando muda.
  static void sync({required bool on}) {
    if (!Platform.isAndroid || on == _on) return;
    _on = on;
    _call('spaceNotice', {'on': on});
  }

  /// O que a análise achou: quanto dá para liberar e os maiores motivos, em palavras.
  static void found(int bytes, String what) {
    if (!Platform.isAndroid || (bytes, what) == _found) return;
    _found = (bytes, what);
    _call('spaceFound', {'bytes': bytes, 'what': what});
  }

  static Future<void> _call(String method, Object args) async {
    try {
      await _channel.invokeMethod<void>(method, args);
    } on PlatformException {
      // o aviso é um extra: falhar aqui não atrapalha o app
    } on MissingPluginException {
      // testes
    }
  }
}
