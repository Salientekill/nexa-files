import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/moved_paths.dart';
import 'package:nexa_files/core/play_queue.dart';
import 'package:nexa_files/core/transfer.dart';
import 'package:nexa_files/ui/browser/browser_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('o caminho segue a pasta renomeada, o que está dentro dela e trocas de nome', () {
    const moves = {'/a/fotos': '/a/imagens', '/a/fotos/2024': '/b/2024', '/x': '/y', '/y': '/x'};
    expect(movedPath('/a/fotos', moves), '/a/imagens');
    expect(movedPath('/a/fotos/praia/1.jpg', moves), '/a/imagens/praia/1.jpg');
    expect(movedPath('/a/fotos/2024/1.jpg', moves), '/b/2024/1.jpg', reason: 'vale a mudança mais específica');
    expect(movedPath('/a/fotos2/1.jpg', moves), '/a/fotos2/1.jpg', reason: 'nome parecido não conta');
    expect([movedPath('/x/1', moves), movedPath('/y/1', moves)], ['/y/1', '/x/1']);
    const same = ['/c', '/d'];
    expect(identical(movedPaths(same, moves), same), isTrue);
    expect(movedPaths(['/a/fotos', '/a/imagens', '/c'], moves), ['/a/imagens', '/c'], reason: 'sem repetir');
  });

  test('favorito, fixado, oculto e janela acompanham a pasta renomeada', () {
    final app = AppState.instance, ctrl = BrowserController.instance;
    final before = (app.bookmarks, app.hiddenPaths, app.pinnedPaths, app.defaultTabs, app.settings);
    app
      ..bookmarks = const ['/m/fotos', '/m/outra']
      ..hiddenPaths = const ['/m/fotos/secreta']
      ..pinnedPaths = const ['/m/fotos']
      ..defaultTabs = const ['/m/fotos/2024']
      ..settings = app.settings.copyWith(downloadDir: '/m/fotos/baixados');
    final tab = BrowserTab('/m/fotos/2024', root: '/m')..history.add('/m/fotos');
    ctrl.tabs.add(tab);
    app.pathsMoved(const {'/m/fotos': '/n/imagens'});
    expect(app.bookmarks, ['/n/imagens', '/m/outra']);
    expect(app.hiddenPaths, ['/n/imagens/secreta'], reason: 'oculto não pode reaparecer por ser renomeado');
    expect(app.isPinned('/n/imagens'), isTrue);
    expect(app.defaultTabs, ['/n/imagens/2024']);
    expect(app.settings.downloadDir, '/n/imagens/baixados');
    expect([tab.path, tab.history.first], ['/n/imagens/2024', '/n/imagens']);
    ctrl.tabs.remove(tab);
    app
      ..bookmarks = before.$1
      ..hiddenPaths = before.$2
      ..pinnedPaths = before.$3
      ..defaultTabs = before.$4
      ..settings = before.$5;
  });

  group('mover e desfazer', () {
    late Directory dir;
    String at(String p) => [dir.path, ...p.split('/')].join(Platform.pathSeparator);
    void file(String p, String text) => File(at(p))
      ..createSync(recursive: true)
      ..writeAsStringSync(text);
    setUp(() => dir = Directory.systemTemp.createTempSync('nexa_undo'));
    tearDown(() {
      TransferTask.debugForceCopyMove = false;
      dir.deleteSync(recursive: true);
    });

    for (final copying in [false, true]) {
      test('volta para as pastas e os nomes de antes (${copying ? 'outro volume' : 'mesmo volume'})', () async {
        TransferTask.debugForceCopyMove = copying;
        file('a/nota.txt', 'da a');
        file('b/pasta/dentro.txt', 'da b');
        file('destino/nota.txt', 'já estava');
        final task = TransferTask(sources: [at('a/nota.txt'), at('b/pasta')], targetDir: at('destino'), move: true);
        await task.run();
        expect(task.errors, isEmpty);
        final placed = task.moved[at('a/nota.txt')]!;
        expect(placed, isNot(at('destino/nota.txt')), reason: 'manter os dois');
        expect(task.moved[at('b/pasta')], at('destino/pasta'));
        expect(task.undoable, isTrue);

        final undo = TransferTask.undo(task);
        await undo.run();
        expect([undo.state, undo.errors], [TransferState.done, isEmpty]);
        expect(File(at('a/nota.txt')).readAsStringSync(), 'da a');
        expect(File(at('b/pasta/dentro.txt')).readAsStringSync(), 'da b');
        expect(File(at('destino/nota.txt')).readAsStringSync(), 'já estava');
        expect(Directory(at('destino')).listSync(), hasLength(1));
        expect(undo.moved[placed], at('a/nota.txt'), reason: 'as marcações voltam junto');
        expect(undo.undoable, isFalse);
      });
    }

    test('o lugar antigo foi ocupado: volta com outro nome, sem apagar o novo', () async {
      file('a/nota.txt', 'antiga');
      Directory(at('destino')).createSync();
      final task = TransferTask(sources: [at('a/nota.txt')], targetDir: at('destino'), move: true);
      await task.run();
      file('a/nota.txt', 'nova');
      final undo = TransferTask.undo(task);
      await undo.run();
      expect(File(at('a/nota.txt')).readAsStringSync(), 'nova');
      expect(File(undo.moved.values.single).readAsStringSync(), 'antiga');
    });

    test('copiar, e mover substituindo, não oferecem desfazer', () async {
      file('a/nota.txt', 'nova');
      file('destino/nota.txt', 'antiga');
      final copy = TransferTask(sources: [at('a/nota.txt')], targetDir: at('destino'), move: false);
      await copy.run();
      expect([copy.undoable, copy.moved], [false, isEmpty]);
      final move = TransferTask(
        sources: [at('a/nota.txt')],
        targetDir: at('destino'),
        move: true,
        policy: ConflictPolicy.overwrite,
      );
      await move.run();
      expect(move.undoable, isFalse, reason: 'o arquivo substituído não volta');
      expect(move.moved, {at('a/nota.txt'): at('destino/nota.txt')}, reason: 'mas as marcações seguem');
    });

    test('"substituir" um arquivo por uma pasta de mesmo nome: anota onde a pasta ficou de verdade', () async {
      file('a/coisa/x.txt', 'x');
      file('destino/coisa', 'sou um arquivo');
      final task = TransferTask(
        sources: [at('a/coisa')],
        targetDir: at('destino'),
        move: true,
        policy: ConflictPolicy.overwrite,
      );
      await task.run();
      final to = task.moved.values.single;
      expect(to, isNot(at('destino/coisa')));
      expect(File(joinPath(to, 'x.txt')).existsSync(), isTrue);
    });

    test('músicas renomeadas continuam na playlist', () async {
      final store = PlaylistStore(at('playlists.json'));
      await store.addTo('Treino', ['/m/a.mp3', '/m/b.mp3']);
      await store.moved(const {'/m': '/musicas'});
      expect((await store.load()).single.paths, ['/musicas/a.mp3', '/musicas/b.mp3']);
    });
  });
}
