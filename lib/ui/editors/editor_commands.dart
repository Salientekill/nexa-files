import 'package:re_editor/re_editor.dart';

import 'quick_keys.dart';

/// Prefixo de comentário de linha da linguagem (null = a linguagem não tem, ex.: XML).
String? commentPrefix(String? language) => switch (language) {
  'Dart' || 'JavaScript' || 'TypeScript' || 'Kotlin' || 'Java' || 'C' || 'C++' || 'C#' || 'Go' || 'Rust' => '//',
  'PHP' || 'Swift' || 'Gradle' || 'SCSS' => '//',
  'Python' || 'Shell' || 'YAML' || 'Ruby' || 'INI/TOML' || 'Properties' || 'PowerShell' || 'Dockerfile' => '#',
  'SQL' || 'Lua' => '--',
  'Batch' => 'REM',
  'Smali' => '#',
  _ => null,
};

/// Comenta as linhas da seleção; se todas já estão comentadas, descomenta (Ctrl+/ do VS Code).
void toggleLineComment(CodeLineEditingController c, String prefix) {
  final sel = c.selection;
  final first = sel.startIndex, last = sel.endIndex;
  final lines = [for (var i = first; i <= last; i++) c.codeLines[i].text];
  final filled = lines.where((l) => l.trim().isNotEmpty);
  final remove = filled.isNotEmpty && filled.every((l) => l.trimLeft().startsWith(prefix));
  final out = [
    for (final l in lines)
      if (l.trim().isEmpty)
        l
      else if (remove)
        l.replaceFirst(RegExp('${RegExp.escape(prefix)} ?'), '')
      else
        '${l.substring(0, l.length - l.trimLeft().length)}$prefix ${l.trimLeft()}',
  ];
  c.replaceSelection(
    out.join('\n'),
    CodeLineSelection(baseIndex: first, baseOffset: 0, extentIndex: last, extentOffset: lines.last.length),
  );
}

/// Atalhos de CTRL + letra (teclado do celular pela barra, ou teclado físico).
/// [actions] traz os que dependem da tela (salvar, buscar…); a letra vem em minúscula.
Map<String, void Function()> editorCtrlActions(
  CodeLineEditingController c, {
  String? comment,
  Map<String, void Function()> screen = const {},
}) => {
  'a': c.selectAll,
  'c': c.copy,
  'x': c.cut,
  'v': c.paste,
  'z': c.undo,
  'y': c.redo,
  'l': () => c.selectLine(c.selection.extentIndex),
  'k': c.deleteSelectionLines,
  'd': () => duplicateLineDown(c),
  if (comment != null) '/': () => toggleLineComment(c, comment),
  ...screen,
};
