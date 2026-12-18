import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/saf.dart';
import 'package:nexa_files/core/transfer.dart';

/// SAF de mentira: os ids "primary:Android/data/..." viram arquivos em [root]. Imita o Android onde importa:
/// criar com um nome que já existe vira "nome (1)" sem avisar (DocumentsContract.createDocument).
class FakeSaf {
  FakeSaf(this.root);
  final String root;
  final calls = <String>[];

  String _file(Object? doc) => '$root/${(doc as String).split(':').last}';

  String _free(String parent, String name) {
    var path = '$parent/$name';
    for (var i = 1; FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound; i++) {
      path = '$parent/$name ($i)';
    }
    return path;
  }

  String _id(String file) => 'primary:${file.substring(root.length + 1)}';

  Future<Object?> handle(MethodCall call) async {
    final a = (call.arguments as Map?) ?? const {};
    calls.add(call.method);
    switch (call.method) {
      case 'type':
        return switch (FileSystemEntity.typeSync(_file(a['doc']))) {
          FileSystemEntityType.directory => 'dir',
          FileSystemEntityType.file => 'file',
          _ => null,
        };
      case 'create':
        final path = _free(_file(a['doc']), a['name'] as String);
        a['dir'] == true ? Directory(path).createSync() : File(path).createSync();
        return _id(path);
      case 'copyIn':
        final dest = _free(_file(a['doc']), a['name'] as String);
        final src = a['src'] as String;
        if (FileSystemEntity.isDirectorySync(src)) {
          Directory(dest).createSync();
          for (final f in Directory(src).listSync(recursive: true).whereType<File>()) {
            File('$dest/${f.path.substring(src.length + 1)}')
              ..createSync(recursive: true)
              ..writeAsBytesSync(f.readAsBytesSync());
          }
        } else {
          File(src).copySync(dest);
        }
        return 1;
      case 'delete':
        File(_file(a['doc'])).deleteSync();
        return null;
      case 'rename':
        final from = _file(a['doc']);
        final to = _free(parentOf(from), a['name'] as String);
        File(from).renameSync(to);
        return _id(to);
    }
    throw MissingPluginException(call.method);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late FakeSaf saf;
  const app = '/storage/emulated/0/Android/data/com.game';

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('saf_');
    Directory('${tmp.path}/saf/Android/data/com.game').createSync(recursive: true);
    Directory('${tmp.path}/local').createSync();
    saf = FakeSaf('${tmp.path}/saf');
    debugSafState(grants: ['primary:Android/data/com.game']);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('nexa/saf'),
      saf.handle,
    );
  });

  tearDown(() {
    debugSafState();
    tmp.deleteSync(recursive: true);
  });

  String inSaf(String rel) => '${saf.root}/Android/data/com.game/$rel';
  String local(String rel) => '${tmp.path}/local/$rel';

  test('mover para Android/data apaga a origem (antes virava cópia)', () async {
    File(local('save.dat')).writeAsStringSync('novo');
    Directory(local('mods/a')).createSync(recursive: true);
    File(local('mods/a/m.txt')).writeAsStringSync('m');
    final t = TransferTask(sources: [local('save.dat'), local('mods')], targetDir: app, move: true);
    await t.run();
    expect(t.state, TransferState.done, reason: '${t.errors}');
    expect(File(inSaf('save.dat')).readAsStringSync(), 'novo');
    expect(File(inSaf('mods/a/m.txt')).readAsStringSync(), 'm');
    expect(File(local('save.dat')).existsSync(), isFalse);
    expect(Directory(local('mods')).existsSync(), isFalse);
  });

  test('conflito em Android/data: pular pula e substituir troca o conteúdo', () async {
    File(inSaf('config.ini')).writeAsStringSync('antigo');
    File(local('config.ini')).writeAsStringSync('novo');

    final skip = TransferTask(
      sources: [local('config.ini')],
      targetDir: app,
      move: false,
      policy: ConflictPolicy.skip,
    );
    await skip.run();
    expect(File(inSaf('config.ini')).readAsStringSync(), 'antigo');
    expect(File(inSaf('config.ini (1)')).existsSync(), isFalse);

    final over = TransferTask(
      sources: [local('config.ini')],
      targetDir: app,
      move: true,
      policy: ConflictPolicy.overwrite,
    );
    await over.run();
    expect(over.state, TransferState.done, reason: '${over.errors}');
    expect(File(inSaf('config.ini')).readAsStringSync(), 'novo');
    expect(Directory(inSaf('')).listSync().map((e) => baseName(e.path)), ['config.ini']); // sem .nexa-tmp nem (1)
    expect(File(local('config.ini')).existsSync(), isFalse);
  });

  test('manter os dois em Android/data dá o nome que o arquivo ganhou de fato', () async {
    File(inSaf('a.txt')).writeAsStringSync('1');
    expect(baseName(await uniquePath(app, 'a.txt')), 'a (1).txt');
    expect(baseName(await uniquePath(app, 'b.txt')), 'b.txt');
  });

  test('nova pasta, novo arquivo e renomear recusam nome em uso em vez de criar "(1)"', () async {
    File(inSaf('a.txt')).writeAsStringSync('1');
    File(inSaf('b.txt')).writeAsStringSync('2');
    await expectLater(createTextFile(app, 'a.txt'), throwsA(isA<FileSystemException>()));
    await expectLater(createFolder(app, 'a.txt'), throwsA(isA<FileSystemException>()));
    await expectLater(renameEntry('$app/b.txt', 'a.txt'), throwsA(isA<FileSystemException>()));
    expect(await createFolder(app, 'nova'), '$app/nova');
    expect(Directory(inSaf('nova')).existsSync(), isTrue);
    expect(await renameEntry('$app/b.txt', 'c.txt'), '$app/c.txt');
    expect(File(inSaf('c.txt')).readAsStringSync(), '2');
  });

  test('gravar de volta troca o arquivo sem deixar o temporário', () async {
    File(inSaf('notas.txt')).writeAsStringSync('antes');
    File(local('edit.txt')).writeAsStringSync('depois');
    await safReplaceFile(local('edit.txt'), '$app/notas.txt');
    expect(File(inSaf('notas.txt')).readAsStringSync(), 'depois');
    expect(Directory(inSaf('')).listSync(), hasLength(1));
  });
}
