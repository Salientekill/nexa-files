import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/ui/vault/vault_open.dart';
import 'package:nexa_files/ui/viewers/now_playing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('np_vault_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tmp.path,
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('trancar o cofre para a música do cofre antes de apagar a cópia', () async {
    final dir = await VaultOpen.prepare();
    final song = File(joinPath(dir, 'segredo.mp3'))..writeAsBytesSync([0, 1, 2]);
    final np = NowPlaying.instance;

    np.open(song.path, list: [song.path]);
    expect(np.active, isTrue);
    expect(VaultOpen.unsaved, hasLength(1), reason: 'o cofre espera a música parar');

    await VaultOpen.finish(); // o que trancar o cofre faz
    expect(np.active, isFalse);
    expect(VaultOpen.unsaved, isEmpty);
    expect(song.existsSync(), isFalse);
  });

  test('música de fora do cofre não se prende a ele', () async {
    await VaultOpen.prepare();
    final song = File(joinPath(tmp.path, 'livre.mp3'))..writeAsBytesSync([0, 1, 2]);
    final np = NowPlaying.instance;

    np.open(song.path, list: [song.path]);
    expect(VaultOpen.unsaved, isEmpty);
    await VaultOpen.finish();
    expect(np.active, isTrue);
    await np.stop();
  });
}
