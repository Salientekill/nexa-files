import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('nexa/platform');

/// Widget da tela inicial do Android (StorageWidget.kt): ele lê o espaço sozinho; daqui vão o tema e a cor, e o aviso
/// de que algo mudou. Fora do Android nada acontece.
abstract final class HomeWidget {
  static (String, int, int)? _style;

  /// [mode]: "system", "light" ou "dark". Chamado a cada desenho do app; só avisa quando muda.
  static void style(String mode, {required int light, required int dark}) {
    final next = (mode, light, dark);
    if (!Platform.isAndroid || next == _style) return;
    _style = next;
    _call('widgetStyle', {'mode': mode, 'light': light, 'dark': dark});
  }

  static void refresh() => _call('widgetRefresh');

  /// O launcher aceita que o app peça para colocar o widget? (Android 8+)
  static Future<bool> canPin() async => await _call('widgetCanPin') ?? false;

  /// Pede ao launcher; é ele quem confirma com a pessoa.
  static Future<void> pin() => _call('widgetPin');

  static Future<bool?> _call(String method, [Object? args]) async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<bool>(method, args);
    } on PlatformException {
      return null; // o widget é um extra: falhar aqui não atrapalha o app
    } on MissingPluginException {
      return null; // testes
    }
  }
}
