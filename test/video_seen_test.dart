import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/resume_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('NOVO: só vídeo que chegou depois do primeiro uso e ainda não foi aberto', () async {
    final tmp = Directory.systemTemp.createTempSync('seen_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tmp.path,
    );
    final before = DateTime.now().subtract(const Duration(days: 1));
    expect(VideoSeen.isNew('/v/a.mp4', DateTime.now()), isFalse, reason: 'antes de carregar não marca nada');
    await VideoSeen.preload();
    final after = DateTime.now().add(const Duration(seconds: 1));
    expect(VideoSeen.isNew('/v/velho.mp4', before), isFalse, reason: 'já estava no aparelho');
    expect(VideoSeen.isNew('/v/a.mp4', after), isTrue);
    await VideoSeen.markSeen('/v/a.mp4');
    expect(VideoSeen.isNew('/v/a.mp4', after), isFalse);
    expect(File('${tmp.path}/video_seen.json').readAsStringSync(), contains('/v/a.mp4'));
  });
}
