import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/batch_rename.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/platform_bridge.dart';
import 'package:nexa_files/core/transfer.dart';
import 'package:nexa_files/core/trash.dart';

// Perda de dados em copiar/mover/substituir/renomear: o que já estava no disco não pode sumir por
// um atalho (link), uma diferença só de maiúsculas ou uma troca que falhou no meio.

void main() {
  late Directory tmp;
  String p(String rel) => joinPath(tmp.path, rel.replaceAll('/', Platform.pathSeparator));
  void write(String rel, String content) => File(p(rel))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);
  List<String> names(String rel) => (Directory(p(rel)).listSync().map((e) => baseName(e.path)).toList()..sort());

  setUp(() => tmp = Directory.systemTemp.createTempSync('nexa_safety_'));
  tearDown(() {
    TransferTask.debugForceCopyMove = false;
    tmp.deleteSync(recursive: true);
  });

  group('mover entre volumes (copiar e apagar)', () {
    test('pasta: origem sai inteira, destino completo', () async {
      TransferTask.debugForceCopyMove = true;
      write('src/F/a.txt', 'a');
      write('src/F/sub/b.txt', 'b');
      Directory(p('src/F/vazia')).createSync();
      Directory(p('dst')).createSync();
      final t = TransferTask(sources: [p('src/F')], targetDir: p('dst'), move: true);
      await t.run();
      expect(t.state, TransferState.done);
      expect(t.errors, isEmpty);
      expect(File(p('dst/F/sub/b.txt')).readAsStringSync(), 'b');
      expect(Directory(p('dst/F/vazia')).existsSync(), isTrue);
      expect(Directory(p('src/F')).existsSync(), isFalse);
    });

    test('substituir: troca o destino e só depois apaga a origem', () async {
      for (final cross in [false, true]) {
        TransferTask.debugForceCopyMove = cross;
        write('o$cross/a.txt', 'novo');
        write('d$cross/a.txt', 'antigo');
        final t = TransferTask(
          sources: [p('o$cross/a.txt')],
          targetDir: p('d$cross'),
          move: true,
          policy: ConflictPolicy.overwrite,
        );
        await t.run();
        expect(t.state, TransferState.done, reason: 'cross=$cross');
        expect(File(p('d$cross/a.txt')).readAsStringSync(), 'novo');
        expect(names('d$cross'), ['a.txt'], reason: 'sem temporário');
        expect(File(p('o$cross/a.txt')).existsSync(), isFalse);
      }
    });

    test('link dentro da pasta: não copia e não apaga nada da origem', () async {
      if (Platform.isWindows) return; // link exige privilégio no Windows
      TransferTask.debugForceCopyMove = true;
      write('alvo.txt', 'fora');
      write('src/F/a.txt', 'a');
      Link(p('src/F/atalho')).createSync(p('alvo.txt'));
      Directory(p('dst')).createSync();
      final t = TransferTask(sources: [p('src/F')], targetDir: p('dst'), move: true);
      await t.run();
      expect(t.errors, isNotEmpty);
      expect(File(p('src/F/a.txt')).readAsStringSync(), 'a');
      expect(Link(p('src/F/atalho')).existsSync(), isTrue);
    });
  });

  group('mesmo item por outro caminho', () {
    test('substituir não apaga o próprio arquivo visto por um link da pasta', () async {
      if (Platform.isWindows) return;
      write('real/foto.jpg', 'unica');
      Link(p('apelido')).createSync(p('real'));
      for (final move in [false, true]) {
        final t = TransferTask(
          sources: [p('real/foto.jpg')],
          targetDir: p('apelido'),
          move: move,
          policy: ConflictPolicy.overwrite,
        );
        await t.run();
        expect(t.errors, isEmpty);
      }
      expect(File(p('real/foto.jpg')).readAsStringSync(), 'unica');
      // Copiar sobre si mesmo vira "manter os dois"; mover não faz nada.
      expect(names('real'), ['foto (1).jpg', 'foto.jpg']);
    });

    test('copiar pasta para dentro dela mesma por um link falha em vez de encher o disco', () async {
      if (Platform.isWindows) return;
      write('DCIM/a.jpg', 'a');
      Link(p('sdcard')).createSync(tmp.path);
      final t = TransferTask(sources: [p('DCIM')], targetDir: p('sdcard/DCIM/sub'), move: false);
      Directory(p('DCIM/sub')).createSync();
      await t.run();
      expect(t.state, TransferState.failed);
      expect(names('DCIM'), ['a.jpg', 'sub']);
      expect(names('DCIM/sub'), isEmpty);
    });

    test('mover um link para dentro da pasta que ele aponta continua permitido', () async {
      if (Platform.isWindows) return;
      Directory(p('pasta')).createSync();
      Link(p('atalho')).createSync(p('pasta'));
      final t = TransferTask(sources: [p('atalho')], targetDir: p('pasta'), move: true);
      await t.run();
      expect(t.state, TransferState.done);
      expect(Link(p('pasta/atalho')).existsSync(), isTrue);
    });
  });

  group('renomear em lote', () {
    test('só maiúsculas diferentes: não sobrescreve outro arquivo num sistema que diferencia', () async {
      write('Foto.JPG', 'selecionada');
      write('foto.jpg', 'outra');
      if (names('').length != 2) return; // sistema que não diferencia maiúsculas (Windows, Android)
      await expectLater(applyRename(tmp.path, ['Foto.JPG'], ['foto.jpg']), throwsA(isA<FileSystemException>()));
      expect(File(p('Foto.JPG')).readAsStringSync(), 'selecionada');
      expect(File(p('foto.jpg')).readAsStringSync(), 'outra');
    });

    test('trocar só as maiúsculas do próprio item continua funcionando', () async {
      write('Foto.JPG', 'x');
      expect(await applyRename(tmp.path, ['Foto.JPG'], ['foto.jpg']), 1);
      expect(names(''), ['foto.jpg']);
      expect(File(p('foto.jpg')).readAsStringSync(), 'x');
    });
  });

  test('nome único reservado: envios simultâneos do mesmo nome não caem no mesmo arquivo', () async {
    final paths = await Future.wait([for (var i = 0; i < 8; i++) claimUniquePath(tmp.path, 'foto.jpg')]);
    expect(paths.toSet().length, 8);
    for (final path in paths) {
      expect(File(path).existsSync(), isTrue);
    }
  });

  test('saveStream não mistura dois downloads com o mesmo nome', () async {
    final results = await Future.wait([
      saveStream(tmp.path, 'a.bin', Stream.fromIterable([List.filled(1000, 1)])),
      saveStream(tmp.path, 'a.bin', Stream.fromIterable([List.filled(10, 2)])),
    ]);
    expect(results.toSet().length, 2);
    final sizes = [for (final r in results) File(r).lengthSync()]..sort();
    expect(sizes, [10, 1000]);
  });

  test('lixeira: restaurar ainda funciona com o .json gravado com flush', () async {
    write('d/n.txt', 'oi');
    final trash = Trash([StorageVolume(path: tmp.path, label: 't', total: 0, free: 0)], home: tmp.path);
    final item = await trash.moveToTrash(p('d/n.txt'));
    expect(File(await trash.restore(item)).readAsStringSync(), 'oi');
  });
}
