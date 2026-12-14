import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/archive_ops.dart';

void main() {
  // O zip pode vir de fora (envio por código): nada pode sair da pasta de destino.
  test('zip não grava fora da pasta, nem por "..", nem por link', () async {
    final dir = await Directory.systemTemp.createTemp('nexa_zip');
    addTearDown(() => dir.delete(recursive: true));
    final outside = Directory('${dir.path}/fora')..createSync();
    final zip = File('${dir.path}/mau.zip')
      ..writeAsBytesSync(
        ZipEncoder().encode(
          Archive()
            ..addFile(ArchiveFile.string('../fora/a.txt', 'x'))
            ..addFile(ArchiveFile.symlink('atalho', outside.path))
            ..addFile(ArchiveFile.symlink('sobe', '../fora'))
            ..addFile(ArchiveFile.string('atalho/b.txt', 'x'))
            ..addFile(ArchiveFile.string('sobe/c.txt', 'x'))
            ..addFile(ArchiveFile.string('bom.txt', 'ok')),
        ),
      );
    try {
      extractZip(zip.path, '${dir.path}/destino');
    } on Object {
      // recusar o zip inteiro também serve
    }
    expect(outside.listSync(), isEmpty);
  });
}
