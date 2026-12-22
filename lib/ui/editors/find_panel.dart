import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import '../../core/text_encoding.dart' show expandReplacement, regexReplaceAll;
import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';

/// Barra de localizar/substituir do editor (o re_editor só traz o controlador, não a interface).
class FindPanel extends StatelessWidget implements PreferredSizeWidget {
  const FindPanel({super.key, required this.controller, required this.readOnly, this.editing});
  final CodeFindController controller;
  final bool readOnly;
  // Para substituir com grupos ($1, $&) no modo regex: o re_editor só troca pelo texto literal.
  final CodeLineEditingController? editing;

  RegExp? get _regex {
    final option = controller.value?.option;
    return option != null && option.regex && editing != null ? option.regExp : null;
  }

  void _replaceOne() {
    final re = _regex, sel = controller.currentMatchSelection, ed = editing;
    if (re == null || sel == null || ed == null) return controller.replaceMatch();
    ed.selection = sel;
    final m = re.firstMatch(ed.selectedText);
    final with_ = controller.replaceInputController.text;
    ed.replaceSelection(m == null ? with_ : expandReplacement(m, with_), sel);
  }

  void _replaceAll() {
    final re = _regex, ed = editing;
    if (re == null || ed == null) return controller.replaceAllMatches();
    final out = regexReplaceAll(ed.text, re, controller.replaceInputController.text);
    if (out == ed.text) return;
    ed
      ..selectAll()
      ..replaceSelection(out);
  }

  @override
  Size get preferredSize {
    final value = controller.value;
    if (value == null) return Size.zero;
    return Size.fromHeight(value.replaceMode && !readOnly ? 112 : 60);
  }

  @override
  Widget build(BuildContext context) {
    final value = controller.value;
    if (value == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final result = value.result;
    final count = result == null || result.matches.isEmpty
        ? (controller.findInputController.text.isEmpty ? '' : '0')
        : '${result.index + 1}/${result.matches.length}';
    InputDecoration deco(String hint) => InputDecoration(
      hintText: hint,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    );
    return Material(
      color: scheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
        // O re_editor empilha o painel sobre o código: precisa ocupar só a própria altura.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Botões compactos: em tela de celular, 6 botões de 48dp deixavam ~100dp para o texto.
            IconButtonTheme(
              data: IconButtonThemeData(
                style: IconButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(36, 40),
                  padding: const EdgeInsets.all(6),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller.findInputController,
                      focusNode: controller.findInputFocusNode,
                      decoration: deco(value.option.regex ? l10n.editorFindRegex : l10n.editorFind)
                          .copyWith(suffixText: count.isEmpty ? null : ' $count'),
                      onSubmitted: (_) => controller.nextMatch(),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.editorMatchCase,
                    isSelected: value.option.caseSensitive,
                    icon: const LineIcon(Icons.text_fields_rounded),
                    onPressed: controller.toggleCaseSensitive,
                  ),
                  IconButton(
                    tooltip: l10n.editorRegex,
                    isSelected: value.option.regex,
                    icon: const LineIcon(Icons.data_object_rounded),
                    onPressed: controller.toggleRegex,
                  ),
                  IconButton(
                    tooltip: l10n.editorPrevious,
                    icon: const LineIcon(Icons.keyboard_arrow_up_rounded),
                    onPressed: controller.previousMatch,
                  ),
                  IconButton(
                    tooltip: l10n.editorNext,
                    icon: const LineIcon(Icons.keyboard_arrow_down_rounded),
                    onPressed: controller.nextMatch,
                  ),
                  if (!readOnly)
                    IconButton(
                      tooltip: l10n.replace,
                      isSelected: value.replaceMode,
                      icon: const LineIcon(Icons.find_replace_rounded),
                      onPressed: controller.toggleMode,
                    ),
                  IconButton(
                    tooltip: l10n.close,
                    icon: const LineIcon(Icons.close_rounded),
                    onPressed: controller.close,
                  ),
                ],
              ),
            ),
            if (value.replaceMode && !readOnly) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller.replaceInputController,
                      focusNode: controller.replaceInputFocusNode,
                      decoration: deco(value.option.regex ? l10n.editorReplaceWithRegex : l10n.editorReplaceWith),
                    ),
                  ),
                  TextButton(onPressed: _replaceOne, child: Text(l10n.replace)),
                  TextButton(onPressed: _replaceAll, child: Text(l10n.editorReplaceAll)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
