import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/ui/editors/problems.dart';

void main() {
  final BracketMessages msg = (unclosed: (b) => 'aberto $b', unexpected: (b) => 'sobra $b');
  List<Problem> f(String text, String? lang, [String ext = '']) => findProblems(text, lang, ext, msg);

  test('colchetes: sem par, sobra e o que está em string ou comentário não conta', () {
    expect(f('const nada {\n\n  }\n', 'JavaScript'), isEmpty);
    expect(f('const a = [1, 2;\n', 'JavaScript'), [(line: 0, col: 10, message: 'aberto [', hint: false)]);
    expect(f('f(x));\n', 'Dart'), [(line: 0, col: 4, message: 'sobra )', hint: false)]);
    // O } fecha o { certo: só o [ e o ( ficam sem fechar, nada em cascata.
    expect(f('const l = [1, 2;\nfunction f() {\n  return (l.length;\n}\n', 'JavaScript'), [
      (line: 0, col: 10, message: 'aberto [', hint: false),
      (line: 2, col: 9, message: 'aberto (', hint: false),
    ]);
    expect(f('s = "(";\n// )\n/* { */ x = `[`;\n', 'TypeScript'), isEmpty);
    expect(f('a = (1  # )\n', 'Python'), [(line: 0, col: 4, message: 'aberto (', hint: false)]);
    expect(f('a = (', 'Markdown'), isEmpty); // linguagem sem verificador
  });

  test('JSON, XML e YAML: erro na linha certa; jsonc aceita comentário', () {
    expect(f('{\n  "a": 1,\n}', 'JSON', 'json').single.line, 2);
    expect(f('{"a": 1}', 'JSON', 'json'), isEmpty);
    expect(f('// x\n{}', 'JSON', 'jsonc'), isEmpty);
    expect(f('<a>\n<b></a>', 'XML/HTML', 'xml').single.line, 1);
    expect(f('<div><p>html solto</div>', 'XML/HTML', 'html'), isEmpty); // HTML não é XML: não acusa
    expect(f('a: 1\n b: 2', 'YAML'), hasLength(1));
    expect(f('a: 1\nb: [2, 3]', 'YAML'), isEmpty);
  });
}
