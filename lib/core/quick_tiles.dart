import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('nexa/platform');

/// Botões do Nexa no painel rápido do Android (QuickTiles.kt).
enum QuickTile { scan, pc, clean, send }

typedef QuickTilesState = ({bool canAsk, Set<QuickTile> added});

abstract final class QuickTiles {
  static Future<QuickTilesState> state() async {
    final m = await _call<Map<Object?, Object?>>('tiles');
    final added = (m?['added'] as List? ?? const []).toSet();
    return (
      canAsk: m?['canAsk'] == true,
      added: {
        for (final t in QuickTile.values)
          if (added.contains(t.name)) t,
      },
    );
  }

  /// O Android pergunta à pessoa. Diz se o botão ficou no painel.
  static Future<bool> ask(QuickTile tile) async => await _call<bool>('tileAsk', {'tile': tile.name}) ?? false;

  static Future<T?> _call<T>(String method, [Object? args]) async {
    if (!Platform.isAndroid && !Platform.environment.containsKey('FLUTTER_TEST')) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
