import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'problems.dart';

/// Erros reais de JS/TS, como o Acode: o compilador do TypeScript (assets/ts) roda numa WebView
/// que nunca vai para a tela, criada só na primeira vez que um arquivo .js/.ts é analisado. O texto
/// não sai do aparelho: a página só carrega os próprios scripts (CSP sem rede).
/// shortcut: só Android; Windows precisaria de outro plugin de WebView. Ligar lá se pedirem.
class TsCheck {
  static bool get supported => !kIsWeb && Platform.isAndroid;

  static Future<WebViewController>? _ready;

  /// Diagnósticos do arquivo [name] com o conteúdo [text].
  static Future<List<Problem>> check(String name, String text) async {
    final web = await (_ready ??= _start());
    Object? v = await web.runJavaScriptReturningResult(
      'JSON.stringify(tsCheck(${jsonEncode(name)}, ${jsonEncode(text)}))',
    );
    // O Android devolve o texto do JSON às vezes já entre aspas: desembrulha até virar lista.
    while (v is String) {
      v = jsonDecode(v);
    }
    if (v is! List) throw StateError('tsCheck devolveu $v'); // erro de JS chega como null
    return tsProblems(v);
  }

  static Future<WebViewController> _start() async {
    final loaded = Completer<void>();
    final web = WebViewController();
    try {
      await web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await web.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => loaded.isCompleted ? null : loaded.complete(),
          // Nada de sair da página local.
          onNavigationRequest: (r) =>
              r.url.startsWith('file:') ? NavigationDecision.navigate : NavigationDecision.prevent,
        ),
      );
      await web.loadFlutterAsset('assets/ts/index.html');
      await loaded.future.timeout(const Duration(seconds: 30));
      return web;
    } catch (_) {
      _ready = null; // deixa tentar de novo na próxima análise
      rethrow;
    }
  }
}

/// Converte a resposta da página em problemas; categoria 1 do TypeScript é erro, o resto (aviso,
/// sugestão) vira dica.
List<Problem> tsProblems(List raw) => [
  for (final d in raw.cast<Map>())
    (line: d['line'] as int, col: d['col'] as int, message: '${d['msg']} (TS${d['code']})', hint: d['cat'] != 1),
];

/// Junta os problemas do TypeScript com os de colchetes: os de colchetes só ficam nas linhas em que o
/// TypeScript não achou erro, para não repetir o mesmo defeito com outra frase.
List<Problem> mergeProblems(List<Problem> brackets, List<Problem> ts) {
  final lines = {for (final p in ts) p.line};
  final out = [...ts, ...brackets.where((p) => !lines.contains(p.line))];
  out.sort((a, b) => a.line != b.line ? a.line - b.line : a.col - b.col);
  return out;
}
