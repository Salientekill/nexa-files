import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

typedef Pos = ({int line, int col});

const _open = '([{', _close = ')]}';
const _scanLines = 3000; // shortcut: o par mais longe que isso não é achado; um parser por linguagem acharia
const _scanChars = 200000; // arquivo minificado numa linha só: não trava o redesenho

/// Colchete, parêntese ou chave junto do cursor e o par dele. Sem nenhum junto do cursor, o bloco
/// que envolve o cursor. Texto entre aspas na mesma linha é ignorado.
(Pos, Pos)? matchBrackets(String Function(int) lineAt, int lineCount, int line, int col) {
  final text = lineAt(line);
  if (text.length > _scanChars) return null;
  for (final c in [col - 1, col]) {
    if (c < 0 || c >= text.length || _inQuotes(text, c)) continue;
    final ch = text[c];
    if (_open.contains(ch)) {
      final end = _scan(lineAt, lineCount, (line: line, col: c), forward: true);
      return end == null ? null : ((line: line, col: c), end);
    }
    if (_close.contains(ch)) {
      final start = _scan(lineAt, lineCount, (line: line, col: c), forward: false);
      return start == null ? null : (start, (line: line, col: c));
    }
  }
  final start = _scan(lineAt, lineCount, (line: line, col: col), forward: false);
  if (start == null) return null;
  final end = _scan(lineAt, lineCount, start, forward: true);
  return end == null ? null : (start, end);
}

bool _inQuotes(String s, int col) {
  String? q;
  for (var i = 0; i < col; i++) {
    final ch = s[i];
    if (q != null) {
      if (ch == r'\') {
        i++;
      } else if (ch == q) {
        q = null;
      }
    } else if (ch == '"' || ch == "'" || ch == '`') {
      q = ch;
    }
  }
  return q != null;
}

/// Anda a partir de [from] (sem contar ele) até o primeiro colchete do outro lado com profundidade 0.
Pos? _scan(String Function(int) lineAt, int lineCount, Pos from, {required bool forward}) {
  var depth = 0, budget = _scanChars;
  final last = forward ? (from.line + _scanLines).clamp(0, lineCount - 1) : (from.line - _scanLines).clamp(0, 1 << 30);
  for (var l = from.line; forward ? l <= last : l >= last; forward ? l++ : l--) {
    final s = lineAt(l);
    if ((budget -= s.length) < 0) return null;
    final all = _bracketCols(s);
    final cols = l != from.line
        ? all
        : [
            for (final c in all)
              if (forward ? c > from.col : c < from.col) c,
          ];
    for (final c in forward ? cols : cols.reversed) {
      if (forward == _open.contains(s[c])) {
        depth++;
      } else if (depth == 0) {
        return (line: l, col: c);
      } else {
        depth--;
      }
    }
  }
  return null;
}

/// Colunas de ( [ { ) ] } fora de aspas, numa passada só pela linha.
List<int> _bracketCols(String s) {
  final out = <int>[];
  String? q;
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (q != null) {
      if (ch == r'\') {
        i++;
      } else if (ch == q) {
        q = null;
      }
    } else if (ch == '"' || ch == "'" || ch == '`') {
      q = ch;
    } else if (_open.contains(ch) || _close.contains(ch)) {
      out.add(i);
    }
  }
  return out;
}

/// Faixa estreita na margem: pinta de azul as linhas do bloco do cursor e marca os dois colchetes
/// do par no texto (ideia do Acode).
class BracketGuide extends StatelessWidget {
  const BracketGuide({super.key, required this.controller, required this.notifier});
  final CodeLineEditingController controller;
  final CodeIndicatorValueNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: 6,
      height: double.infinity,
      child: CustomPaint(painter: _GuidePainter(controller, notifier, color)),
    );
  }
}

class _GuidePainter extends CustomPainter {
  _GuidePainter(this.c, this.notifier, this.color) : super(repaint: Listenable.merge([c, notifier]));
  final CodeLineEditingController c;
  final CodeIndicatorValueNotifier notifier;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paragraphs = notifier.value?.paragraphs;
    final sel = c.selection;
    if (paragraphs == null || paragraphs.isEmpty || !sel.isCollapsed) return;
    final lines = c.codeLines;
    final pair = matchBrackets((i) => lines[i].text, lines.length, sel.extentIndex, sel.extentOffset);
    if (pair == null) return;
    final (open, close) = pair;
    final bar = Paint()..color = color;
    final mark = Paint()..color = color.withValues(alpha: .35);
    for (final p in paragraphs) {
      if (p.index < open.line || p.index > close.line) continue;
      canvas.drawRect(Rect.fromLTRB(2, p.top, 5, p.bottom), bar);
      for (final b in [open, close]) {
        if (b.line != p.index) continue;
        // O texto começa logo à direita da margem: o retângulo sai desta faixa e cai sobre o colchete.
        for (final r in p.getRangeRects(TextRange(start: b.col, end: b.col + 1))) {
          canvas.drawRect(r.shift(Offset(size.width, p.top)), mark);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_GuidePainter old) => old.color != color || old.c != c || old.notifier != notifier;
}
