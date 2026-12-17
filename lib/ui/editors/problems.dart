import 'dart:convert';

import 'package:xml/xml.dart';
import 'package:yaml/yaml.dart';

/// Problema achado no arquivo; [line] e [col] começam em 0; [hint] é aviso/sugestão, não erro.
typedef Problem = ({int line, int col, String message, bool hint});

/// Mensagens do verificador de colchetes (vêm traduzidas da tela).
typedef BracketMessages = ({String Function(String) unclosed, String Function(String) unexpected});

const _cLike = {
  'Dart', 'JavaScript', 'TypeScript', 'Kotlin', 'Java', 'CSS', 'SCSS', 'C', 'C++', 'C#', 'Go', 'Rust', 'PHP', //
  'Swift', 'Gradle',
};

/// Problemas do arquivo, como o painel "Problemas" do Acode: JSON, XML e YAML pelo leitor de verdade;
/// nas linguagens com chaves e no Python, colchetes/parênteses/chaves sem par.
/// shortcut: não é um compilador; no Android, JS/TS ganham os erros reais pelo ts_check.dart.
List<Problem> findProblems(String text, String? language, String ext, BracketMessages msg) {
  if (language == 'JSON' && ext != 'jsonc') return _json(text);
  if (language == 'YAML') return _yaml(text);
  if (const {'xml', 'svg', 'xaml', 'plist'}.contains(ext)) return _xml(text);
  if (_cLike.contains(language)) return _brackets(text, msg, hash: false);
  if (language == 'Python') return _brackets(text, msg, hash: true);
  return const [];
}

Problem _at(String text, int offset, String message) {
  final before = text.substring(0, offset.clamp(0, text.length));
  final line = '\n'.allMatches(before).length;
  return (line: line, col: before.length - before.lastIndexOf('\n') - 1, message: message, hint: false);
}

List<Problem> _json(String text) {
  if (text.trim().isEmpty) return const [];
  try {
    jsonDecode(text);
    return const [];
  } on FormatException catch (e) {
    return [_at(text, e.offset ?? 0, e.message)];
  }
}

List<Problem> _yaml(String text) {
  try {
    loadYamlStream(text);
    return const [];
  } on YamlException catch (e) {
    final s = e.span?.start;
    return [(line: s?.line ?? 0, col: s?.column ?? 0, message: e.message, hint: false)];
  }
}

List<Problem> _xml(String text) {
  if (text.trim().isEmpty) return const [];
  try {
    XmlDocument.parse(text);
    return const [];
  } on XmlFormatException catch (e) {
    // Erro de leitura e tag trocada (</a> no lugar de </b>) trazem linha e coluna.
    return [(line: e.line - 1, col: e.column - 1, message: e.message, hint: false)];
  } on XmlException catch (e) {
    return [(line: 0, col: 0, message: e.message, hint: false)];
  }
}

/// Anda pelo texto pulando strings e comentários e confere os pares ( [ {.
List<Problem> _brackets(String text, BracketMessages msg, {required bool hash}) {
  const pairs = {')': '(', ']': '[', '}': '{'};
  final stack = <(String, int)>[];
  final out = <Problem>[];
  String? quote; // aspas abertas
  var block = false, lineComment = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    final next = i + 1 < text.length ? text[i + 1] : '';
    if (ch == '\n') {
      lineComment = false;
      if (quote == '"' || quote == "'") quote = null; // aspas simples não passam da linha
      continue;
    }
    if (lineComment) continue;
    if (block) {
      if (ch == '*' && next == '/') {
        block = false;
        i++;
      }
      continue;
    }
    if (quote != null) {
      if (ch == r'\') {
        i++;
      } else if (ch == quote) {
        quote = null;
      }
      continue;
    }
    if (hash ? ch == '#' : (ch == '/' && next == '/')) {
      lineComment = true;
    } else if (!hash && ch == '/' && next == '*') {
      block = true;
      i++;
    } else if (ch == '"' || ch == "'" || ch == '`') {
      quote = ch;
    } else if (ch == '(' || ch == '[' || ch == '{') {
      stack.add((ch, i));
    } else if (pairs.containsKey(ch)) {
      final k = stack.lastIndexWhere((e) => e.$1 == pairs[ch]);
      if (k < 0) {
        out.add(_at(text, i, msg.unexpected(ch)));
      } else {
        // Fecha a abertura certa mais funda; as do meio é que ficaram sem fechar.
        for (final (o, j) in stack.sublist(k + 1)) {
          out.add(_at(text, j, msg.unclosed(o)));
        }
        stack.removeRange(k, stack.length);
      }
      if (out.length >= 50) return out;
    }
  }
  for (final (ch, i) in stack.reversed.take(50 - out.length)) {
    out.add(_at(text, i, msg.unclosed(ch)));
  }
  out.sort((a, b) => a.line != b.line ? a.line - b.line : a.col - b.col);
  return out;
}
