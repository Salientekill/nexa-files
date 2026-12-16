import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/platform_bridge.dart';
import 'package:nexa_files/core/transfer.dart';
import 'package:nexa_files/core/trash.dart';

/// Casos de PC: links simbólicos e permissões no Linux, nomes reservados do Windows.
void main() {
  late Directory tmp;
  String p(String rel) => '${tmp.path}/$rel';
  int mode(String path) => FileStat.statSync(path).mode & 0x1FF;
  void chmod(String m, String path) => expect(Process.runSync('chmod', [m, path]).exitCode, 0);

  setUp(() async => tmp = await Directory.systemTemp.createTemp('nexa_desktop'));
  tearDown(() => tmp.delete(recursive: true));

  group('links (Linux)', () {
    setUp(() {
      Directory(p('pasta')).createSync();
      File(p('pasta/dentro.txt')).writeAsStringSync('x');
      Link(p('link_pasta')).createSync(p('pasta'));
      Link(p('quebrado')).createSync(p('nao_existe'));
    });

    test('apagar link para pasta ou quebrado apaga só o link', () async {
      await deletePermanently(p('link_pasta'));
      await deletePermanently(p('quebrado'));
      expect(FileSystemEntity.typeSync(p('link_pasta'), followLinks: false), FileSystemEntityType.notFound);
      expect(FileSystemEntity.typeSync(p('quebrado'), followLinks: false), FileSystemEntityType.notFound);
      expect(File(p('pasta/dentro.txt')).existsSync(), isTrue);
    });

    test('renomear link para pasta e link quebrado', () async {
      expect(await renameEntry(p('link_pasta'), 'atalho'), p('atalho'));
      expect(await renameEntry(p('quebrado'), 'quebrado2'), p('quebrado2'));
      expect(Link(p('atalho')).targetSync(), p('pasta'));
      expect(Link(p('quebrado2')).targetSync(), p('nao_existe'));
    });

    test('lixeira e mover funcionam com links', () async {
      final trash = Trash([StorageVolume(path: tmp.path, label: 't', total: 0, free: 0)], home: tmp.path);
      final item = await trash.moveToTrash(p('link_pasta'));
      expect(FileSystemEntity.typeSync(p('link_pasta'), followLinks: false), FileSystemEntityType.notFound);
      expect(await trash.restore(item), p('link_pasta'));
      expect(Link(p('link_pasta')).targetSync(), p('pasta'));

      Directory(p('dst')).createSync();
      final move = TransferTask(sources: [p('quebrado'), p('link_pasta')], targetDir: p('dst'), move: true);
      await move.run();
      expect(move.state, TransferState.done, reason: '${move.errors}');
      expect(Link(p('dst/link_pasta')).targetSync(), p('pasta'));
      expect(Link(p('dst/quebrado')).targetSync(), p('nao_existe'));
      expect(File(p('pasta/dentro.txt')).existsSync(), isTrue);
    });
  }, skip: !Platform.isLinux);

  group('permissões (Linux)', () {
    test('salvar por cima mantém 0600 e o executável', () async {
      final secret = File(p('.env'))..writeAsStringSync('A=1');
      final script = File(p('run.sh'))..writeAsStringSync('#!/bin/sh');
      chmod('600', secret.path);
      chmod('750', script.path);
      await writeAtomic(secret.path, 'A=2'.codeUnits);
      await writeAtomic(script.path, '#!/bin/sh\necho'.codeUnits);
      expect(secret.readAsStringSync(), 'A=2');
      expect(mode(secret.path), 0x180); // 0600
      expect(mode(script.path), 0x1E8); // 0750
    });

    test('copiar mantém as permissões de cada arquivo', () async {
      File(p('src/chave'))
        ..createSync(recursive: true)
        ..writeAsStringSync('k');
      File(p('src/bin/tool')).createSync(recursive: true);
      chmod('600', p('src/chave'));
      chmod('755', p('src/bin/tool'));
      Directory(p('dst')).createSync();
      final t = TransferTask(sources: [p('src')], targetDir: p('dst'), move: false);
      await t.run();
      expect(t.state, TransferState.done);
      expect(mode(p('dst/src/chave')), 0x180);
      expect(mode(p('dst/src/bin/tool')), 0x1ED); // 0755
    });
  }, skip: !Platform.isLinux);

  group('nomes', () {
    test('nomes de dispositivo do Windows, com e sem extensão', () {
      for (final n in ['COM4', 'com9.txt', 'LPT7', 'LPT¹', 'COM³.log', 'nul.tar.gz']) {
        expect(validateName(n), isNotNull, reason: n);
      }
      for (final n in ['COM10', 'LPT0.txt', 'console', 'COMx']) {
        expect(validateName(n), isNull, reason: n);
      }
    });

    test('limite de 255 conta bytes fora do Windows', () {
      final accented = 'ç' * 200; // 200 caracteres, 400 bytes em UTF-8
      expect(validateName(accented), Platform.isWindows ? isNull : isNotNull);
      expect(validateName('a' * 255), isNull);
      expect(validateName('a' * 256), isNotNull);
    });
  });
}
