import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/batch_rename.dart';
import 'package:nexa_files/core/downloader.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/jobs.dart';
import 'package:path_provider/path_provider.dart';

Future<int> _dies(Report _) async {
  Future<void>.delayed(Duration.zero, () => throw StateError('quebrou fora do try'));
  await Future<void>.delayed(const Duration(minutes: 1));
  return 1;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('sec_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tmp.path,
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('bloqueio do app e servidores SSH confiáveis sobrevivem a reabrir; importar não mexe neles', () async {
    final app = AppState.instance;
    // Trava: nunca gravar na pasta real de dados do app.
    expect((await getApplicationSupportDirectory()).path, tmp.path);
    await app.load();
    app.updateSettings(app.settings.copyWith(appLock: true, lockServers: true));
    app.trustHost('casa:22', 'ssh-rsa SHA256:abc');
    await Future<void>.delayed(const Duration(milliseconds: 500));
    app
      ..settings = const Settings()
      ..knownHosts = const {};
    await app.load();
    expect(app.settings.appLock, isTrue);
    expect(app.knownHosts, {'casa:22': 'ssh-rsa SHA256:abc'});

    app.importJson(
      jsonEncode({
        'nexaSettings': 1,
        'settings': {'appLock': false, 'lockServers': false},
        'knownHosts': {'casa:22': 'falsa'},
      }),
    );
    expect(app.settings.appLock, isTrue);
    expect(app.settings.lockServers, isTrue);
    expect(app.knownHosts['casa:22'], 'ssh-rsa SHA256:abc');
    app.updateSettings(const Settings());
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });

  test('tarefa que quebra fora do try falha em vez de girar para sempre', () async {
    await expectLater(Job.start(_dies).result.timeout(const Duration(seconds: 20)), throwsA(contains('quebrou')));
  });

  test('nome de download com %XX antigo (Latin-1) não derruba', () {
    expect(DownloadTask.nameFrom(Uri.parse('http://x/a%C3%A7%C3%A3o.zip'), null), 'ação.zip');
    expect(DownloadTask.nameFrom(Uri.parse('http://x/a%E7.zip'), null), 'a%E7.zip');
  });

  test('renomear em lote que falha no meio de uma troca devolve tudo intacto', () async {
    String p(String n) => joinPath(tmp.path, n);
    File(p('a')).writeAsStringSync('A');
    File(p('b')).writeAsStringSync('B');
    File(p('c')).writeAsStringSync('C');
    // a<->b dá certo e o terceiro falha: nome impossível.
    await expectLater(
      applyRename(tmp.path, ['a', 'b', 'c'], ['b', 'a', 'x' * 400]),
      throwsA(isA<FileSystemException>()),
    );
    expect([for (final n in 'abc'.split('')) File(p(n)).readAsStringSync()], ['A', 'B', 'C']);
    expect(tmp.listSync().length, 3);
  });

  test('mudar só maiúsculas no nome funciona', () async {
    final f = File(joinPath(tmp.path, 'Foto.jpg'))..writeAsStringSync('x');
    expect(baseName(await renameEntry(f.path, 'foto.jpg')), 'foto.jpg');
    expect(tmp.listSync().map((e) => baseName(e.path)), ['foto.jpg']);
  });
}
