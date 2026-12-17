import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/network/nearby_share.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('nexa_atomic'));
  tearDown(() => dir.delete(recursive: true));

  test('grava por cima e não deixa sobras', () async {
    final f = File('${dir.path}/a.txt')..writeAsStringSync('antigo');
    await writeAtomic(f.path, 'novo'.codeUnits);
    expect(f.readAsStringSync(), 'novo');
    expect(dir.listSync(), hasLength(1));
  });

  test('se a troca falha, o que existia fica e a sobra é apagada', () async {
    Directory('${dir.path}/a.txt').createSync(); // não dá para trocar uma pasta por um arquivo
    File('${dir.path}/a.txt/dentro').writeAsStringSync('x');
    await expectLater(writeAtomic('${dir.path}/a.txt', [1]), throwsA(isA<FileSystemException>()));
    expect(dir.listSync().map((e) => baseName(e.path)), ['a.txt']);
    expect(File('${dir.path}/a.txt/dentro').existsSync(), isTrue);
  });

  test('grava por cima de arquivo somente leitura e mantém 0444', () async {
    final f = File('${dir.path}/ro.txt')..writeAsStringSync('antigo');
    await Process.run('chmod', ['444', f.path]);
    await writeAtomic(f.path, 'novo'.codeUnits);
    expect(f.readAsStringSync(), 'novo');
    expect(f.statSync().mode & 0x1FF, 0x124); // 0444
  }, skip: !Platform.isLinux);

  test('receber: apaga pedaços antigos, e só eles', () async {
    final old = DateTime.now().subtract(const Duration(days: 1));
    Directory('${dir.path}/sub').createSync();
    final stale = File('${dir.path}/sub/v.mp4.nexa-part')
      ..writeAsStringSync('x')
      ..setLastModifiedSync(old);
    final recent = File('${dir.path}/b.nexa-part')..writeAsStringSync('x');
    final mine = File('${dir.path}/foto.jpg')
      ..writeAsStringSync('x')
      ..setLastModifiedSync(old);
    final r = NearbyReceiver(name: 'x', saveDir: dir.path, accept: (_) async => false);
    await r.start(udpPort: 0);
    await r.stop();
    expect([stale.existsSync(), recent.existsSync(), mine.existsSync()], [false, true, true]);
  });
}
