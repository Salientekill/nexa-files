import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:logging/logging.dart';

import 'fs.dart';

// Diagnóstico de travamentos (ANR): quadros lentos, isolate da interface bloqueado e operações
// pesadas vão para diag/perf.log no diretório do app (rotativo, pequeno). O lado Android grava
// diag/watchdog.log com a pilha da thread principal. Só nomes de telas e tempos: nada de conteúdo.
// Modo desenvolvedor (desligado por padrão): diag/dev.log com erros, debugPrint, eventos do player
// e o log do fvp/libmdk. Esse pode ter nomes de arquivos; só existe se o usuário ligar.

const slowFrameMs = 700;
const _lagCheck = Duration(milliseconds: 250);
const _maxLogBytes = 256 * 1024;
const _maxDevBytes = 1024 * 1024;
const _apps = MethodChannel('nexa/apps');

class PerfLog {
  PerfLog._();
  static final instance = PerfLog._();

  String? _dir;
  String screen = '-';
  Future<void> _tail = Future.value();
  final observer = _ScreenObserver();
  bool _dev = false;
  StreamSubscription<LogRecord>? _devSub;
  final _print = debugPrint;

  String? get dir => _dir;

  /// Liga a coleta: tempos de quadro e um relógio que mede atrasos do loop de eventos.
  void start(String supportDir) {
    if (_dir != null) return;
    _dir = joinPath(supportDir, 'diag');
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    var last = DateTime.now();
    Timer.periodic(_lagCheck, (_) {
      final now = DateTime.now();
      final lag = now.difference(last).inMilliseconds - _lagCheck.inMilliseconds;
      last = now;
      if (lag >= slowFrameMs) log('isolate da interface bloqueado ~${lag}ms');
    });
    _hookErrors();
    log('início');
  }

  // Erros sem tratamento e mensagens do debugPrint (onde o app engole falhas) vão para o dev.log.
  void _hookErrors() {
    final flutterError = FlutterError.onError;
    FlutterError.onError = (d) {
      dev('FlutterError: ${d.exceptionAsString()}\n${d.stack}');
      flutterError?.call(d);
    };
    final platformError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (e, s) {
      dev('erro não tratado: $e\n$s');
      return platformError?.call(e, s) ?? false;
    };
    debugPrint = (message, {wrapWidth}) {
      _print(message, wrapWidth: wrapWidth);
      if (message != null) dev('print: $message');
    };
  }

  /// Liga/desliga o modo desenvolvedor (chamado sempre que as configurações mudam).
  void setDev(bool on) {
    if (on == _dev) return;
    _dev = on;
    if (on) {
      if (_dir case final dir?) Directory(dir).createSync(recursive: true);
      Logger.root.level = Level.FINE; // nível "debug" do libmdk; FINEST registraria cada quadro
      _devSub = Logger.root.onRecord.listen((r) => dev('${r.loggerName}/${r.level.name}: ${r.message}'));
      dev('modo desenvolvedor ligado');
    } else {
      _devSub?.cancel();
      _devSub = null;
      Logger.root.level = Level.INFO;
    }
  }

  /// Linha do modo desenvolvedor; não faz nada com ele desligado.
  // Síncrona: se o app travar logo depois (ex.: dentro do libmdk), a fila assíncrona nunca roda e a
  // linha que mais importa se perde. Sem flush: o sistema grava mesmo se o processo for morto.
  void dev(String message) {
    final dir = _dir;
    if (!_dev || dir == null) return;
    final file = File(joinPath(dir, 'dev.log'));
    try {
      if (file.existsSync() && file.lengthSync() > _maxDevBytes) file.renameSync('${file.path}.1');
      file.writeAsStringSync('${DateTime.now().toIso8601String()} [$screen] $message\n', mode: FileMode.append);
    } on FileSystemException catch (e) {
      _print('perf: falha ao gravar: $e');
    }
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      final total = t.totalSpan.inMilliseconds;
      if (total < slowFrameMs) continue;
      log(
        'quadro lento ${total}ms (build ${t.buildDuration.inMilliseconds}ms, '
        'raster ${t.rasterDuration.inMilliseconds}ms)',
      );
    }
  }

  /// Mede [work] e registra quando passa de [thresholdMs].
  T measure<T>(String what, T Function() work, {int thresholdMs = 100}) {
    final sw = Stopwatch()..start();
    try {
      return work();
    } finally {
      if (sw.elapsedMilliseconds >= thresholdMs) log('$what: ${sw.elapsedMilliseconds}ms');
    }
  }

  /// Uma linha com data e tela atual. A escrita é assíncrona e em fila (nunca trava a interface).
  void log(String message) {
    final line = '${DateTime.now().toIso8601String()} [$screen] $message';
    _print('perf: $line');
    _write('perf.log', line, _maxLogBytes);
  }

  // _print, não debugPrint: uma falha ao gravar não pode virar outra linha do dev.log.
  void _write(String name, String line, int maxBytes) {
    final dir = _dir;
    if (dir == null) return;
    _tail = _tail
        .then((_) => _append(dir, name, line, maxBytes))
        .catchError((Object e) => _print('perf: falha ao gravar: $e'));
  }

  static Future<void> _append(String dir, String name, String line, int maxBytes) async {
    final file = File(joinPath(dir, name));
    await Directory(dir).create(recursive: true);
    if (await file.exists() && await file.length() > maxBytes) {
      await file.rename(joinPath(dir, '$name.1'));
    }
    await File(joinPath(dir, name)).writeAsString('$line\n', mode: FileMode.append, flush: true);
  }

  /// Junta os registros (perf e watchdog) num .txt em [destDir]; devolve o caminho.
  Future<String> export(String destDir, {String header = ''}) async {
    await _tail;
    final dir = _dir;
    final out = StringBuffer('Nexa Files — diagnóstico\n$header\n');
    for (final name in const ['watchdog.log.1', 'watchdog.log', 'perf.log.1', 'perf.log', 'dev.log.1', 'dev.log']) {
      final f = File(joinPath(dir ?? '', name));
      if (dir == null || !await f.exists()) continue;
      out
        ..writeln('\n===== $name =====')
        ..write(await f.readAsString());
    }
    if (_dev && Platform.isAndroid) out.write('\n===== logcat (só deste app) =====\n${await _logcat()}');
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final target = joinPath(destDir, 'nexa-diagnostico-$stamp.txt');
    await Directory(destDir).create(recursive: true);
    await File(target).writeAsString(out.toString(), flush: true);
    return target;
  }
}

Future<String> _logcat() async {
  try {
    return await _apps.invokeMethod<String>('logcat') ?? '';
  } on PlatformException catch (e) {
    return 'falha ao ler: $e';
  }
}

/// Guarda o nome da tela do topo (tipo do widget da página: "ItemsPage", "BrowserPage"…).
class _ScreenObserver extends NavigatorObserver {
  final _stack = <String>[];

  void _set() => PerfLog.instance.screen = _stack.isEmpty ? '-' : _stack.last;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route.settings.name ?? route.runtimeType.toString());
    _set();
    final index = _stack.length - 1;
    // O widget da página só existe depois do primeiro quadro da rota.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final name = route is ModalRoute ? _pageName(route.subtreeContext) : null;
      if (name != null && index < _stack.length) {
        _stack[index] = name;
        _set();
      }
    });
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_stack.isNotEmpty) _stack.removeLast();
    _set();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => didPop(route, previousRoute);
}

final _pagePattern = RegExp(r'(Page|Viewer|Editor|Player|Shell|Sheet)$');

/// Primeiro widget com cara de tela abaixo de [context] (busca limitada; null se não achar).
String? _pageName(BuildContext? context) {
  if (context == null) return null;
  String? found;
  var budget = 60;
  void visit(Element e) {
    if (found != null || budget-- <= 0) return;
    final type = e.widget.runtimeType.toString();
    if (_pagePattern.hasMatch(type)) {
      found = type;
      return;
    }
    e.visitChildren(visit);
  }

  if (context is Element) context.visitChildren(visit);
  return found;
}
