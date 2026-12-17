import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/ui/editors/project_panel.dart';

void main() {
  test('projeto: lista só texto, pula pastas ocultas e de build; busca acha linha', () async {
    final root = Directory.systemTemp.createTempSync('proj_');
    addTearDown(() => root.deleteSync(recursive: true));
    void put(String rel, String text) =>
        (File('${root.path}/$rel')..createSync(recursive: true)).writeAsStringSync(text);
    put('src/app.js', 'const a = 1;\nconst Alvo = 2;\n');
    put('README.md', 'alvo aqui');
    put('node_modules/x/i.js', 'alvo');
    put('.git/config', 'alvo');
    put('foto.jpg', 'alvo');
    final files = (await projectFiles(root.path)).map((p) => p.substring(root.path.length + 1).replaceAll(r'\', '/'));
    expect(files, ['README.md', 'src/app.js']);
    final hits = await searchInFiles(root.path, 'alvo');
    expect(hits.map((h) => (h.line, h.text)), [(0, 'alvo aqui'), (1, 'const Alvo = 2;')]);
  });
}
