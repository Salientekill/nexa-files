import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/archive_multi.dart';
import 'package:nexa_files/core/archive_ops.dart';
import 'package:nexa_files/core/fs.dart';

void main() {
  late Directory tmp;
  late String src;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nexa_7z_');
    src = joinPath(tmp.path, 'pasta');
    Directory(joinPath(src, 'sub')).createSync(recursive: true);
    File(joinPath(src, 'texto.txt')).writeAsStringSync('olá 7z ' * 2000);
    File(joinPath(joinPath(src, 'sub'), 'foto.jpg')).writeAsBytesSync(List.generate(50000, (i) => i * 7 % 256));
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  void expectSameTree(String extractedRoot) {
    expect(File(joinPath(extractedRoot, 'texto.txt')).readAsStringSync(), 'olá 7z ' * 2000);
    expect(
      File(joinPath(joinPath(extractedRoot, 'sub'), 'foto.jpg')).readAsBytesSync(),
      File(joinPath(joinPath(src, 'sub'), 'foto.jpg')).readAsBytesSync(),
    );
  }

  for (final format in [PackFormat.sevenZ, PackFormat.tar]) {
    test('${format.label}: criar, listar e extrair', () async {
      final out = joinPath(tmp.path, 'a.${format.ext}');
      await createMulti([src], out, format, (_) {});
      final names = (await listMulti(out)).where((e) => !e.isDir).map((e) => e.name).toSet();
      expect(names, {'pasta/texto.txt', 'pasta/sub/foto.jpg'});
      final dest = joinPath(tmp.path, 'saida');
      await extractMulti(out, dest, (_) {});
      expectSameTree(joinPath(dest, 'pasta'));
    });
  }

  test('7z com senha: senha certa extrai, errada é reconhecida e não deixa pasta', () async {
    final out = joinPath(tmp.path, 'seguro.7z');
    await createMulti([src], out, PackFormat.sevenZ, (_) {}, password: 'segredo');
    final dest = joinPath(tmp.path, 'saida');
    Object? error;
    try {
      await extractMulti(out, dest, (_) {}, password: 'errada');
    } on Object catch (e) {
      error = e;
    }
    expect(error, isNotNull);
    expect(isPasswordError(error!), isTrue, reason: '$error');
    expect(Directory(dest).existsSync(), isFalse);
    await extractMulti(out, dest, (_) {}, password: 'segredo');
    expectSameTree(joinPath(dest, 'pasta'));
  });

  test('.tar.gz abre como pasta, não como um único arquivo', () async {
    final tar = joinPath(tmp.path, 'a.tar');
    await createMulti([src], tar, PackFormat.tar, (_) {});
    final tgz = joinPath(tmp.path, 'a.tar.gz');
    File(tgz).writeAsBytesSync(gzip.encode(File(tar).readAsBytesSync()));
    final dest = joinPath(tmp.path, 'saida');
    await extractMulti(tgz, dest, (_) {});
    expectSameTree(joinPath(dest, 'pasta'));
  });

  test('pastas contam no teto de itens: só pastas vazias não passam do limite', () async {
    final many = joinPath(tmp.path, 'muitas');
    for (var i = 0; i < 6; i++) {
      Directory(joinPath(many, 'p$i')).createSync(recursive: true);
    }
    final out = joinPath(tmp.path, 'pastas.tar');
    await createMulti([many], out, PackFormat.tar, (_) {});
    final dest = joinPath(tmp.path, 'saida');
    // 7 entradas (a raiz + 6 pastas), nenhum arquivo: antes passava por qualquer teto.
    await expectLater(extractMulti(out, dest, (_) {}, maxEntries: 5), throwsA(isA<FileSystemException>()));
    expect(Directory(dest).existsSync(), isFalse);
    await extractMulti(out, dest, (_) {}, maxEntries: 7);
    expect(Directory(joinPath(joinPath(dest, 'muitas'), 'p5')).existsSync(), isTrue);
  });

  test('nomes de pasta ao extrair', () {
    expect(archiveStem('fotos.tar.gz'), 'fotos');
    expect(archiveStem('Backup.7Z'), 'Backup');
    expect(isArchivePath('x.rar') && isArchivePath('y.tgz') && !isArchivePath('z.txt'), isTrue);
  });

  // Interoperabilidade: o 7z criado aqui precisa abrir no 7-Zip de verdade (só roda se instalado).
  final sevenZip = File(r'C:\Program Files\7-Zip\7z.exe');
  test('7z com senha abre no 7-Zip oficial', () async {
    final out = joinPath(tmp.path, 'interop.7z');
    await createMulti([src], out, PackFormat.sevenZ, (_) {}, password: 'segredo');
    final dest = joinPath(tmp.path, 'pelo7zip');
    final r = await Process.run(sevenZip.path, ['x', '-psegredo', '-o$dest', out, '-y']);
    expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
    expectSameTree(joinPath(dest, 'pasta'));
  }, skip: sevenZip.existsSync() ? false : '7-Zip não instalado');
}
