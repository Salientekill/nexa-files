import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/network/dropbox_fs.dart';

void main() {
  test('caminhos do Dropbox: raiz vira vazio na API', () {
    expect(dropboxApiPath('/'), '');
    expect(dropboxApiPath('/Pasta/arquivo.txt'), '/Pasta/arquivo.txt');
  });

  test('itens da listagem do Dropbox', () {
    final file = dropboxEntry({
      '.tag': 'file',
      'name': 'foto.jpg',
      'path_lower': '/fotos/foto.jpg',
      'path_display': '/Fotos/Foto.jpg',
      'size': 1234,
      'server_modified': '2026-12-30T12:00:00Z',
    });
    expect(file?.path, '/Fotos/Foto.jpg');
    expect(file?.name, 'Foto.jpg');
    expect(file?.isDir, isFalse);
    expect(file?.size, 1234);
    expect(file?.modified, DateTime.utc(2026, 12, 30, 12));

    final folder = dropboxEntry({'.tag': 'folder', 'name': 'Fotos', 'path_display': '/Fotos'});
    expect(folder?.isDir, isTrue);
    expect(folder?.size, 0);

    // Excluídos e itens sem caminho não entram na lista.
    expect(dropboxEntry({'.tag': 'deleted', 'name': 'x', 'path_display': '/x'}), isNull);
    expect(dropboxEntry({'.tag': 'file', 'name': 'x'}), isNull);
  });

  test('Dropbox-API-Arg escapa caracteres fora do ASCII', () {
    final arg = dropboxApiArg({'path': '/Relatório 📄.txt'});
    expect(arg.codeUnits.every((c) => c < 128), isTrue);
    expect(jsonDecode(arg), {'path': '/Relatório 📄.txt'});
  });
}
