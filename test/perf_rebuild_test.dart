import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/archive_ops.dart';
import 'package:nexa_files/core/transfer.dart';

/// Tarefa de mentira: o teste decide quando ela avança.
class _FakeTask extends TransferTask {
  _FakeTask() : super(sources: const [], targetDir: '/tmp', move: false);
  final _go = Completer<void>();
  final _ticked = Completer<void>();

  @override
  Future<void> run() async {
    startRunning();
    for (var i = 0; i < 20; i++) {
      doneBytes = i;
      tick(force: true);
    }
    _ticked.complete();
    await _go.future;
    state = TransferState.done;
    tick(force: true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('progresso da cópia não reconstrói as telas que ouvem o AppState; troca de estado sim', () async {
    final app = AppState.instance;
    var appNotices = 0, taskNotices = 0;
    void onApp() => appNotices++;
    app.addListener(onApp);
    final task = _FakeTask()..addListener(() => taskNotices++);
    app.startTask(task);
    await task._ticked.future;
    expect(taskNotices, greaterThanOrEqualTo(20), reason: 'o cartão da tarefa continua recebendo o progresso');
    // 1 ao entrar na lista + 1 de medindo -> copiando; os 20 tiques de progresso não contam.
    expect(appNotices, 2);
    task._go.complete();
    await Future<void>.delayed(Duration.zero);
    expect(appNotices, 3, reason: 'concluir avisa (o navegador recarrega a pasta)');
    app.dismissTask(task);
    expect(appNotices, 4);
    task
      ..state = TransferState.failed
      ..tick(force: true);
    expect(appNotices, 4, reason: 'tarefa dispensada não fica pendurada no AppState');
    app.removeListener(onApp);
  });

  test('isEntrySelected: pasta escolhida cobre tudo abaixo dela, em qualquer profundidade', () {
    final only = {'a/b', 'x.txt', 'deep/1/2/3'};
    expect(isEntrySelected('a/b', only), isTrue);
    expect(isEntrySelected('a/b/', only), isTrue);
    expect(isEntrySelected('a/b/c/d/e.txt', only), isTrue);
    expect(isEntrySelected('a/bc/d.txt', only), isFalse);
    expect(isEntrySelected('a/c.txt', only), isFalse);
    expect(isEntrySelected('a', only), isFalse, reason: 'escolher a subpasta não leva a pasta mãe');
    expect(isEntrySelected('x.txt', only), isTrue);
    expect(isEntrySelected('y/x.txt', only), isFalse);
    expect(isEntrySelected('deep/1/2/3/4/5.bin', only), isTrue);
    expect(isEntrySelected('deep/1/2/30/5.bin', only), isFalse);
  });

  test('isEntrySelected com milhares de itens escolhidos continua linear', () {
    final only = {for (var i = 0; i < 5000; i++) 'pasta$i'};
    final names = [for (var i = 0; i < 100000; i++) 'pasta${i % 10000}/sub/arquivo$i.jpg'];
    final watch = Stopwatch()..start();
    final hits = names.where((n) => isEntrySelected(n, only)).length;
    expect(hits, 50000);
    // Antes: 100 mil x 5 mil comparações (segundos). Agora: poucas consultas a um Set por entrada.
    expect(watch.elapsedMilliseconds, lessThan(2000));
  });

  test('archiveChildren: barras invertidas e barras no fim', () {
    const entries = [
      ZipEntryInfo(r'win\pasta\a.txt', 3, false),
      ZipEntryInfo('dir//', 0, true),
      ZipEntryInfo('dir/f.txt', 4, false),
    ];
    expect(archiveChildren(entries, '').map((e) => '${e.name}:${e.isDir}:${e.size}'), ['dir:true:4', 'win:true:3']);
    expect(archiveChildren(entries, 'win/pasta').map((e) => e.name), ['win/pasta/a.txt']);
  });
}
