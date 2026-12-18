import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/ui/editors/ts_check.dart';

void main() {
  test('converte a resposta do TypeScript: erro e sugestão, com o código', () {
    final p = tsProblems([
      {'line': 0, 'col': 11, 'code': 1005, 'cat': 1, 'msg': "',' expected."},
      {'line': 0, 'col': 6, 'code': 6133, 'cat': 2, 'msg': "'nada' is declared but its value is never read."},
    ]);
    expect(p, [
      (line: 0, col: 11, message: "',' expected. (TS1005)", hint: false),
      (line: 0, col: 6, message: "'nada' is declared but its value is never read. (TS6133)", hint: true),
    ]);
  });

  test('mescla: colchete só fica onde o TypeScript não acusou nada, em ordem', () {
    const ts = [(line: 2, col: 0, message: "'}' expected. (TS1005)", hint: false)];
    const brackets = [
      (line: 2, col: 3, message: 'aberto {', hint: false),
      (line: 0, col: 1, message: 'aberto (', hint: false),
    ];
    expect(mergeProblems(brackets, ts), [brackets[1], ts[0]]);
  });

  test('node (Windows/Linux): o runner carrega os assets e responde uma linha por pedido', () async {
    final p = await Process.start('node', ['-e', nodeRunner, 'assets/ts']);
    p.stdin.writeln(jsonEncode(['a.js', 'const a = [1, 2;']));
    final line = await p.stdout.transform(utf8.decoder).transform(const LineSplitter()).first;
    p.kill();
    expect(tsProblems(jsonDecode(line) as List).first.message, "',' expected. (TS1005)");
  }, skip: Process.runSync('node', ['--version'], runInShell: true).exitCode != 0 ? 'sem node' : false);

  group('findNode', () {
    test('Windows: só pastas absolutas do PATH, nunca a pasta atual', () {
      final seen = <String>[];
      final f = findNode(
        {'Path': r'.;relativa;"C:\Program Files\nodejs";C:\outro', 'USERPROFILE': r'C:\Users\a'},
        windows: true,
        exists: (f) {
          seen.add(f);
          return f == r'C:\outro\node.exe';
        },
      );
      expect(f, r'C:\outro\node.exe');
      expect(seen.first, r'C:\Program Files\nodejs\node.exe');
      expect(seen.any((s) => !s.startsWith('C:')), isFalse);
    });

    test('Linux pelo menu: sem node no PATH, acha a versão mais nova do nvm', () {
      final f = findNode(
        {'PATH': '/usr/bin', 'HOME': '/home/a'},
        windows: false,
        exists: (f) => f.contains('.nvm'),
        listDirs: (_) => [
          '/home/a/.nvm/versions/node/v9.1.0',
          '/home/a/.nvm/versions/node/v22.3.0',
          '/home/a/.nvm/versions/node/v18.20.1',
        ],
      );
      expect(f, '/home/a/.nvm/versions/node/v22.3.0/bin/node');
    });

    test('PATH vem primeiro; nada encontrado dá null', () {
      expect(findNode({'PATH': '/opt/n/bin', 'HOME': '/h'}, windows: false, exists: (_) => true), '/opt/n/bin/node');
      expect(findNode({'PATH': '/x', 'HOME': '/h'}, windows: false, exists: (_) => false, listDirs: (_) => []), isNull);
    });
  });
}
