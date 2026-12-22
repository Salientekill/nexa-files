import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/folder_compare.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/transfer.dart';
import 'package:nexa_files/l10n/app_localizations.dart';
import 'package:nexa_files/ui/tasks_panel.dart';

/// Tarefa de mentira: roda até o teste mandar terminar.
class _Fake extends TransferTask {
  _Fake(String name, {String to = '/para', super.move = false}) : super(sources: ['/de/$name'], targetDir: to);
  final _go = Completer<void>();
  void finish() => _go.complete();

  @override
  Future<void> run() async {
    totalBytes = 100;
    startRunning();
    await _go.future;
    state = cancelRequested ? TransferState.cancelled : TransferState.done;
    if (move) moved[sources.single] = joinPath(targetDir, baseName(sources.single));
    tick(force: true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final app = AppState.instance;
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('fila_'));
  tearDown(() {
    for (final t in [...app.tasks]) {
      app.dismissTask(t);
    }
    tmp.deleteSync(recursive: true);
  });
  String at(String name) => joinPath(tmp.path, name);
  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 60));

  /// Copia [task] e pausa assim que os bytes andam.
  Future<({Future<void> end})> startAndPause(TransferTask task) async {
    final run = task.run();
    while (!File(at('para/grande.bin')).existsSync()) {
      await Future<void>.delayed(Duration.zero); // sem esperar o aviso, que vem só a cada 120 ms
    }
    task.pause();
    await settle();
    return (end: run);
  }

  group('pausar', () {
    late List<int> data;
    setUp(() {
      data = Uint8List.fromList(List.generate(48 << 20, (i) => (i * 31 + (i >> 20)) & 0xff));
      File(at('grande.bin')).writeAsBytesSync(data);
      Directory(at('para')).createSync();
    });

    test('para de copiar, continua de onde estava e o arquivo chega inteiro', () async {
      final t = TransferTask(sources: [at('grande.bin')], targetDir: at('para'), move: false);
      final run = await startAndPause(t);
      final done = t.doneBytes;
      expect([t.paused, t.pausing, t.state], [true, false, TransferState.running]);
      expect(done, lessThan(data.length));
      await settle();
      expect(t.doneBytes, done, reason: 'pausada não anda');
      expect(t.progressText, isNot(contains('/s')), reason: 'nem mostra velocidade');
      t.resume();
      await run.end;
      expect(t.state, TransferState.done);
      expect(listEquals(File(at('para/grande.bin')).readAsBytesSync(), data), isTrue);
    });

    test('cancelar pausada para e não deixa arquivo pela metade', () async {
      final t = TransferTask(sources: [at('grande.bin')], targetDir: at('para'), move: false);
      final run = await startAndPause(t);
      t.cancel();
      await run.end.timeout(const Duration(seconds: 5));
      expect(t.state, TransferState.cancelled);
      expect(Directory(at('para')).listSync(), isEmpty);
    });

    test('"copiar o que falta" pausa a cópia de dentro', () async {
      final t = CopyMissingTask({
        at('para'): [at('grande.bin')],
      }, to: at('para'));
      final run = await startAndPause(t);
      final done = t.doneBytes;
      await settle();
      expect([t.pausing, t.doneBytes], [false, done]);
      expect(done, lessThan(data.length));
      t.resume();
      await run.end;
      expect(File(at('para/grande.bin')).lengthSync(), data.length);
    });
  });

  group('fila', () {
    test('uma por vez, na ordem; cancelar na fila só tira', () async {
      final a = _Fake('a'), b = _Fake('b'), c = _Fake('c');
      for (final t in [a, b, c]) {
        app.startTask(t);
      }
      expect([a.state, b.state, c.state], [TransferState.running, TransferState.queued, TransferState.queued]);
      b.cancel();
      expect(app.tasks, [a, c]);
      a.finish();
      await settle();
      expect(c.state, TransferState.running);
      c.finish();
    });

    test('"Começar agora" fura a fila; a seguinte espera as duas', () async {
      final a = _Fake('a'), b = _Fake('b'), c = _Fake('c');
      for (final t in [a, b, c]) {
        app.startTask(t);
      }
      app.startNow(b);
      expect(b.state, TransferState.running);
      a.finish();
      await settle();
      expect(c.state, TransferState.queued);
      b.finish();
      await settle();
      expect(c.state, TransferState.running);
      c.finish();
    });

    test('com a única cópia pausada, uma nova começa', () async {
      final a = _Fake('a'), b = _Fake('b');
      app.startTask(a);
      a.pause();
      app.startTask(b);
      expect(b.state, TransferState.running);
      a.resume();
      a.finish();
      b.finish();
    });

    test('quem espera segue o arquivo e a pasta que a anterior moveu', () async {
      final a = _Fake('pasta', to: '/longe', move: true), b = _Fake('pasta/x.txt', to: '/de/pasta/sub');
      app.startTask(a);
      app.startTask(b);
      a.finish();
      await settle();
      expect(b.sources.single.replaceAll(r'\', '/'), '/longe/pasta/x.txt');
      expect(b.targetDir.replaceAll(r'\', '/'), '/longe/pasta/sub');
      b.finish();
    });
  });

  testWidgets('cartão: pausar, continuar, a próxima da fila e quantas mais', (tester) async {
    final a = _Fake('a.txt'), b = _Fake('b.txt'), c = _Fake('c.txt'), d = _Fake('d.txt');
    for (final t in [a, b, c, d]) {
      app.startTask(t);
    }
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(bottomNavigationBar: TasksPanel()),
      ),
    );
    expect(find.text('Na fila'), findsOneWidget);
    expect(find.text('b.txt para para'), findsOneWidget);
    expect(find.text('Mais 2 na fila'), findsOneWidget);
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump();
    expect(a.paused, isTrue);
    expect(find.textContaining('Paus'), findsOneWidget);
    await tester.tap(find.byTooltip('Continuar'));
    await tester.pump();
    expect(a.paused, isFalse);
    await tester.tap(find.byTooltip('Começar agora'));
    await tester.pump();
    expect(b.state, TransferState.running);
    expect(find.text('c.txt para para'), findsOneWidget);
    expect(find.text('Mais 1 na fila'), findsOneWidget);
    c.cancel();
    d.cancel();
    a.finish();
    b.finish();
    await tester.pump(const Duration(seconds: 12));
  });
}
