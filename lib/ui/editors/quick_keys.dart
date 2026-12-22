import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import '../widgets/line_icon.dart';

/// Símbolos que o teclado do celular esconde (segunda página da barra, como no Acode).
/// Pares como "()" entram juntos, com o cursor no meio.
const quickSymbols = [
  '{}', '()', '[]', '""', "''", '<>', ';', '=', ':', '/', r'\', '|', '&', //
  '!', '-', '+', '*', '_', '#', r'$', '`', '%', '?', ',', '.', '@',
];

void insertQuickSymbol(CodeLineEditingController c, String s) {
  c.replaceSelection(s);
  if (s.length == 2) c.moveCursor(AxisDirection.left);
}

/// Copia a linha do cursor para baixo (↓C no Acode).
void duplicateLineDown(CodeLineEditingController c) {
  final i = c.selection.extentIndex;
  final text = c.codeLines[i].text;
  c.replaceSelection('\n$text', CodeLineSelection.collapsed(index: i, offset: text.length));
}

/// Barra de teclas acima do teclado do celular, no jeito do Acode: SHIFT faz as setas selecionarem,
/// CTRL faz a próxima letra digitada virar atalho (Ctrl+S, Ctrl+Z…). Arraste para o lado: símbolos.
class QuickKeysBar extends StatefulWidget {
  const QuickKeysBar({
    super.key,
    required this.controller,
    required this.onSave,
    required this.onFind,
    required this.ctrlActions,
  });
  final CodeLineEditingController controller;
  final VoidCallback onSave, onFind;

  /// CTRL + letra: ver editorCtrlActions.
  final Map<String, void Function()> ctrlActions;

  @override
  State<QuickKeysBar> createState() => _QuickKeysBarState();
}

class _QuickKeysBarState extends State<QuickKeysBar> {
  bool _shift = false, _ctrl = false;
  String _before = '';

  CodeLineEditingController get _c => widget.controller;

  @override
  void dispose() {
    _c.removeListener(_onCtrlLetter);
    super.dispose();
  }

  void _toggleCtrl() {
    setState(() => _ctrl = !_ctrl);
    if (_ctrl) {
      _before = _c.text;
      _c.addListener(_onCtrlLetter);
    } else {
      _c.removeListener(_onCtrlLetter);
    }
  }

  // A letra chega como texto digitado: tira ela do arquivo e executa o atalho.
  void _onCtrlLetter() {
    final text = _c.text;
    if (text == _before) return; // só mudou a seleção
    _c.removeListener(_onCtrlLetter);
    setState(() => _ctrl = false);
    final sel = _c.selection;
    if (text.length != _before.length + 1 || !sel.isCollapsed || sel.extentOffset == 0) return;
    final letter = _c.codeLines[sel.extentIndex].text[sel.extentOffset - 1];
    _c.deleteBackward();
    final action = widget.ctrlActions[letter.toLowerCase()];
    action == null ? insertQuickSymbol(_c, letter) : action(); // não é atalho: devolve a letra
  }

  void _arrow(AxisDirection d) => _shift ? _c.extendSelection(d) : _c.moveCursor(d);

  void _esc() {
    setState(() => _shift = _ctrl = false);
    if (!_c.selection.isCollapsed) return _c.cancelSelection();
    FocusManager.instance.primaryFocus?.unfocus(); // fecha o teclado
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget key(Widget child, VoidCallback onTap, {bool on = false, String? tip}) => Expanded(
      child: Tooltip(
        message: tip ?? '',
        child: InkWell(
          canRequestFocus: false,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            alignment: Alignment.center,
            color: on ? scheme.primary.withValues(alpha: .25) : null,
            child: child,
          ),
        ),
      ),
    );
    Widget label(String s) => Text(s, style: const TextStyle(fontFamily: 'monospace', fontSize: 15));
    Widget icon(IconData i) => LineIcon(i, size: 22);
    Widget row(List<Widget> keys) => Expanded(child: Row(children: keys));

    final actions = Column(
      children: [
        row([
          key(label('SHFT'), () => setState(() => _shift = !_shift), on: _shift),
          key(icon(Icons.keyboard_tab_rounded), _c.applyIndent, tip: 'Tab'),
          key(icon(Icons.search_rounded), widget.onFind),
          key(icon(Icons.undo_rounded), _c.undo),
          key(icon(Icons.redo_rounded), _c.redo),
          key(icon(Icons.keyboard_arrow_up_rounded), () => _arrow(AxisDirection.up)),
          key(icon(Icons.save_rounded), widget.onSave),
          key(label('ESC'), _esc),
        ]),
        row([
          key(label('CTRL'), _toggleCtrl, on: _ctrl),
          key(icon(Icons.first_page_rounded), _shift ? _c.extendSelectionToLineStart : _c.moveCursorToLineStart),
          key(icon(Icons.move_down_rounded), _c.moveSelectionLinesDown),
          key(icon(Icons.move_up_rounded), _c.moveSelectionLinesUp),
          key(icon(Icons.keyboard_arrow_left_rounded), () => _arrow(AxisDirection.left)),
          key(icon(Icons.keyboard_arrow_down_rounded), () => _arrow(AxisDirection.down)),
          key(icon(Icons.keyboard_arrow_right_rounded), () => _arrow(AxisDirection.right)),
          key(icon(Icons.library_add_rounded), () => duplicateLineDown(_c)),
        ]),
      ],
    );
    final half = quickSymbols.length ~/ 2;
    final symbols = Column(
      children: [
        for (final part in [quickSymbols.sublist(0, half), quickSymbols.sublist(half)])
          row([for (final s in part) key(label(s), () => insertQuickSymbol(_c, s))]),
      ],
    );
    // Dentro da região do editor: tocar aqui não tira o foco nem fecha o teclado.
    return CodeEditorTapRegion(
      child: Material(
        color: scheme.surfaceContainerHigh,
        child: SizedBox(height: 88, child: PageView(children: [actions, symbols])),
      ),
    );
  }
}
