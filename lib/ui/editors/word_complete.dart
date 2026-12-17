import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

final _word = RegExp(r'[A-Za-z_$][A-Za-z0-9_$]{2,}');

/// Palavras do próprio arquivo para o autocompletar (ideia do Acode), na ordem em que aparecem.
/// shortcut: no máximo [max] palavras; arquivos enormes ficam só com as primeiras.
List<String> fileWords(String text, {int max = 3000}) {
  final seen = <String>{};
  for (final m in _word.allMatches(text)) {
    if (seen.add(m[0]!) && seen.length >= max) break;
  }
  return seen.toList();
}

/// Lista de sugestões que aparece junto do cursor; toque ou Enter escolhe.
class WordPromptsView extends StatelessWidget implements PreferredSizeWidget {
  const WordPromptsView({super.key, required this.notifier, required this.onSelected});
  final ValueNotifier<CodeAutocompleteEditingValue> notifier;
  final ValueChanged<CodeAutocompleteResult> onSelected;

  static const _row = 36.0, _maxRows = 6;

  @override
  Size get preferredSize => Size(240, min(notifier.value.prompts.length, _maxRows) * _row + 8);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.fromSize(
      size: preferredSize,
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 4,
        child: ValueListenableBuilder(
          valueListenable: notifier,
          builder: (context, v, _) => ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemExtent: _row,
            itemCount: v.prompts.length,
            itemBuilder: (context, i) => InkWell(
              canRequestFocus: false,
              onTap: () => onSelected(v.copyWith(index: i).autocomplete),
              child: Container(
                color: i == v.index ? scheme.primary.withValues(alpha: .15) : null,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  v.prompts[i].word,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
