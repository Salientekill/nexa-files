import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

/// Barra de localizar/substituir do editor (o re_editor só traz o controlador, não a interface).
class FindPanel extends StatelessWidget implements PreferredSizeWidget {
  const FindPanel({super.key, required this.controller, required this.readOnly});
  final CodeFindController controller;
  final bool readOnly;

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
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller.findInputController,
                    focusNode: controller.findInputFocusNode,
                    decoration: deco('Localizar').copyWith(suffixText: count),
                    onSubmitted: (_) => controller.nextMatch(),
                  ),
                ),
                IconButton(
                  tooltip: 'Diferenciar maiúsculas',
                  isSelected: value.option.caseSensitive,
                  icon: const Icon(Icons.text_fields_rounded),
                  onPressed: controller.toggleCaseSensitive,
                ),
                IconButton(
                  tooltip: 'Anterior',
                  icon: const Icon(Icons.keyboard_arrow_up_rounded),
                  onPressed: controller.previousMatch,
                ),
                IconButton(
                  tooltip: 'Próximo',
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  onPressed: controller.nextMatch,
                ),
                if (!readOnly)
                  IconButton(
                    tooltip: 'Substituir',
                    isSelected: value.replaceMode,
                    icon: const Icon(Icons.find_replace_rounded),
                    onPressed: controller.toggleMode,
                  ),
                IconButton(tooltip: 'Fechar', icon: const Icon(Icons.close_rounded), onPressed: controller.close),
              ],
            ),
            if (value.replaceMode && !readOnly) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller.replaceInputController,
                      focusNode: controller.replaceInputFocusNode,
                      decoration: deco('Substituir por'),
                    ),
                  ),
                  TextButton(onPressed: controller.replaceMatch, child: const Text('Substituir')),
                  TextButton(onPressed: controller.replaceAllMatches, child: const Text('Todos')),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
