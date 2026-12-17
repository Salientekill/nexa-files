import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/ui/editors/bracket_match.dart';
import 'package:nexa_files/ui/editors/editor_commands.dart';
import 'package:nexa_files/ui/editors/quick_keys.dart';
import 'package:nexa_files/ui/editors/word_complete.dart';
import 'package:re_editor/re_editor.dart';

void main() {
  test('par de colchetes: junto do cursor, bloco que envolve, aspas ignoradas', () {
    final lines = ['big = [];', 'for (i of blue) {', '  big.push(a[i], "}");', '}'];
    (Pos, Pos)? m(int l, int c) => matchBrackets((i) => lines[i], lines.length, l, c);
    expect(m(1, 17), ((line: 1, col: 16), (line: 3, col: 0))); // logo depois do {
    expect(m(3, 0), ((line: 1, col: 16), (line: 3, col: 0))); // antes do }
    expect(m(2, 4), ((line: 1, col: 16), (line: 3, col: 0))); // dentro do bloco, longe de colchetes
    expect(m(0, 7), ((line: 0, col: 6), (line: 0, col: 7)));
    expect(matchBrackets((i) => ['x = (1'][i], 1, 0, 5), isNull); // sem par
    // Arquivo minificado: uma linha de 150 mil colchetes responde rápido (uma passada, não quadrática).
    final big = '(${'[a"]"]' * 25000}';
    final sw = Stopwatch()..start();
    matchBrackets((i) => big, 1, 0, 1);
    expect(sw.elapsedMilliseconds, lessThan(500));
  });

  test('palavras do arquivo: únicas, na ordem, com 3+ letras e limite', () {
    expect(fileWords('const soma = (a, b) => soma2(a) + \$el_x; soma'), ['const', 'soma', 'soma2', '\$el_x']);
    expect(fileWords('aaa bbb ccc ddd', max: 2), ['aaa', 'bbb']);
  });

  test('teclas rápidas: par com cursor no meio, copiar linha e atalhos de CTRL', () {
    final c = CodeLineEditingController.fromText('x');
    c.selection = const CodeLineSelection.collapsed(index: 0, offset: 1);
    insertQuickSymbol(c, '()');
    insertQuickSymbol(c, ';');
    expect(c.text, 'x(;)');
    duplicateLineDown(c);
    expect(c.text, 'x(;)\nx(;)');
    var saved = false;
    final ctrl = editorCtrlActions(c, comment: '//', screen: {'s': () => saved = true});
    ctrl['z']!();
    expect(c.text, 'x(;)');
    expect(ctrl['q'], isNull);
    ctrl['s']!();
    expect(saved, isTrue);
    ctrl['/']!();
    expect(c.text, '// x(;)');
    ctrl['/']!();
    expect(c.text, 'x(;)');
    c.dispose();
  });
}
