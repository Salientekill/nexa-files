import 'dart:io';

import 'package:flutter/services.dart';

import 'qr_read.dart';

const _channel = MethodChannel('nexa/photos');

/// Pede ao Android para guardar a rede do código. false: abriu a tela de Wi-Fi, e a senha precisa ser colada lá.
Future<bool> joinWifi(QrWifi w) async =>
    await _channel.invokeMethod<bool>('wifi', {
      'name': w.name,
      'password': w.password,
      'type': w.type,
      'hidden': w.hidden,
    }) ??
    false;

/// Copia uma senha; no Android ela não aparece no balão de "copiado".
Future<void> copySecret(String text) => Platform.isAndroid
    ? _channel.invokeMethod('copySecret', {'text': text})
    : Clipboard.setData(ClipboardData(text: text));

/// Abre a tela de novo contato do celular já preenchida.
Future<void> newContact(QrContact c) =>
    _channel.invokeMethod('contact', {'name': c.name, 'company': c.company, 'phones': c.phones, 'mails': c.mails});

bool get canPrint => Platform.isAndroid;

/// Abre a tela de impressão com o PDF. [width] e [height]: o papel, em milímetros (sem eles, A4).
/// [document]: papéis e textos, e não fotos; com senha, falha com o código "locked".
Future<void> printPdf(String path, String name, {int width = 0, int height = 0, bool document = false}) => _channel
    .invokeMethod('print', {'path': path, 'name': name, 'width': width, 'height': height, 'document': document});

/// Grava em [out] um PDF com o texto UTF-8 de [path].
Future<void> textToPdf(String path, String out, {required bool mono}) =>
    _channel.invokeMethod('textPdf', {'path': path, 'out': out, 'mono': mono});

/// O widget de fotos e o aviso de "Neste dia" (PhotoWidget.kt). Fora do Android nada acontece.
abstract final class PhotoWidget {
  static List<String>? _favorites, _hidden;

  /// Chamado a cada mudança do app; só avisa quando estas listas são outras.
  static void update(List<String> favorites, List<String> hidden) {
    if (!Platform.isAndroid || identical(favorites, _favorites) && identical(hidden, _hidden)) return;
    _favorites = favorites;
    _hidden = hidden;
    _call('widgetPhotos', {'favorites': favorites.take(500).toList(), 'hidden': hidden});
  }

  static Future<void> pin() => _call('widgetPin');
  static bool? _notice;

  /// Chamado a cada desenho do app: "Forçar parada" apaga o que estava agendado, e restaurar as configurações o desliga.
  static void dayNotice({required bool on}) {
    if (on == _notice) return;
    _notice = on;
    _call('dayNotice', {'on': on});
  }

  static Future<void> _call(String method, [Object? args]) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>(method, args);
    } on PlatformException {
      // o widget é um extra: falhar aqui não atrapalha o app
    } on MissingPluginException {
      // testes
    }
  }
}
