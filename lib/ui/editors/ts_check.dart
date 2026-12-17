import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'problems.dart';

/// Erros reais de JS/TS, como o Acode: o compilador do TypeScript (assets/ts) roda numa WebView
/// que nunca vai para a tela, criada só na primeira vez que um arquivo .js/.ts é analisado. O texto
/// não sai do aparelho: a página só carrega os próprios scripts (CSP sem rede).
/// No Windows e no Linux o mesmo check.js roda no `node` do sistema (o webview_flutter não existe lá).
/// shortcut: sem Node instalado o PC fica só com os erros de colchetes; embutir um motor JS (QuickJS é
/// lento demais para o compilador de 9 MB) ou o WebView2 se pedirem.
class TsCheck {
  static bool get supported =>
      !kIsWeb && (Platform.isAndroid || (!_noNode && (Platform.isWindows || Platform.isLinux)));

  static Future<WebViewController>? _ready;

  /// Começa a carregar o compilador antes da primeira análise (o editor chama ao abrir um .js/.ts).
  static void warmUp() {
    if (!supported) return;
    if (Platform.isAndroid) {
      (_ready ??= _start()).ignore();
    } else {
      (_node ??= _startNode()).ignore();
    }
  }

  /// Diagnósticos do arquivo [name] com o conteúdo [text].
  static Future<List<Problem>> check(String name, String text) async {
    if (!Platform.isAndroid) return tsProblems(await _askNode(name, text));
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

  static bool _noNode = false;
  static Future<Process>? _node;
  static Stream<String>? _lines;
  static Future<void> _queue = Future.value();

  // Uma pergunta por vez: cada linha enviada ao node volta como uma linha de JSON, na mesma ordem.
  static Future<List> _askNode(String name, String text) {
    final answer = _queue.then((_) async {
      final node = await (_node ??= _startNode());
      final reply = _lines!.first;
      node.stdin.writeln(jsonEncode([name, text]));
      final v = jsonDecode(await reply.timeout(const Duration(seconds: 30)));
      if (v is! List) throw StateError('tsCheck devolveu $v');
      return v;
    });
    _queue = answer.then(
      (_) {},
      onError: (_) {
        // Resposta perdida ou node morto: fecha e sobe outro na próxima análise.
        _node?.then((p) => p.kill(), onError: (_) => false);
        _node = null;
      },
    );
    return answer;
  }

  static Future<Process> _startNode() async {
    // Os assets ficam ao lado do executável: data/flutter_assets (igual no Windows e no Linux).
    final dir = '${File(Platform.resolvedExecutable).parent.path}/data/flutter_assets/assets/ts';
    try {
      final p = await Process.start('node', ['-e', nodeRunner, dir]);
      _lines = p.stdout.transform(utf8.decoder).transform(const LineSplitter()).asBroadcastStream();
      p.stderr.drain<void>();
      return p;
    } on ProcessException {
      _noNode = true; // sem node: não tenta de novo a cada pausa na digitação
      rethrow;
    }
  }
}

/// Carrega os mesmos scripts da página (typescript.js, libs.js, check.js) e responde uma linha por pedido.
const nodeRunner =
    "const fs=require('fs'),vm=require('vm'),d=process.argv[1];globalThis.window=globalThis;"
    "for(const f of ['typescript.js','libs.js','check.js'])vm.runInThisContext(fs.readFileSync(d+'/'+f,'utf8'),{filename:f});"
    "require('readline').createInterface({input:process.stdin}).on('line',l=>{let r=null;"
    "try{const q=JSON.parse(l);r=tsCheck(q[0],q[1])}catch(e){}process.stdout.write(JSON.stringify(r)+'\\n')})";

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
