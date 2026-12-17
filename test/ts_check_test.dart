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
}
