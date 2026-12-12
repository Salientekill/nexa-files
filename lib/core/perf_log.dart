import 'dart:async';
import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'fs.dart';

// Diagnóstico de travamentos (ANR): quadros lentos, isolate da interface bloqueado e operações
// pesadas vão para diag/perf.log no diretório do app (rotativo, pequeno). O lado Android grava
// diag/watchdog.log com a pilha da thread principal. Só nomes de telas e tempos: nada de conteúdo.

const slowFrameMs = 700;
const _lagCheck = Duration(milliseconds: 250);
const _maxLogBytes = 256 * 1024;

class PerfLog {
  PerfLog._();
  static final instance = PerfLog._();

  String? _dir;
  String screen = '-';
  Future<void> _tail = Future.value();
  final observer = _ScreenObserver();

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
    log('início');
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
    debugPrint('perf: $line');
    final dir = _dir;
    if (dir == null) return;
    _tail = _tail.then((_) => _append(dir, line)).catchError((Object e) => debugPrint('perf: falha ao gravar: $e'));
  }

  static Future<void> _append(String dir, String line) async {
    final file = File(joinPath(dir, 'perf.log'));
    await Directory(dir).create(recursive: true);
    if (await file.exists() && await file.length() > _maxLogBytes) {
      await file.rename(joinPath(dir, 'perf.log.1'));
    }
    await File(joinPath(dir, 'perf.log')).writeAsString('$line\n', mode: FileMode.append, flush: true);
  }

  /// Junta os registros (perf e watchdog) num .txt em [destDir]; devolve o caminho.
  Future<String> export(String destDir, {String header = ''}) async {
    await _tail;
    final dir = _dir;
    final out = StringBuffer('Nexa Files — diagnóstico\n$header\n');
    for (final name in const ['watchdog.log.1', 'watchdog.log', 'perf.log.1', 'perf.log']) {
      final f = File(joinPath(dir ?? '', name));
      if (dir == null || !await f.exists()) continue;
      out
        ..writeln('\n===== $name =====')
        ..write(await f.readAsString());
    }
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final target = joinPath(destDir, 'nexa-diagnostico-$stamp.txt');
    await Directory(destDir).create(recursive: true);
    await File(target).writeAsString(out.toString(), flush: true);
    return target;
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
