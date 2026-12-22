import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/format.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

/// "Selecionar tudo" marca no máximo isto: listas de centenas de milhares travariam a tela e a memória.
const selectAllMax = 20000;

/// Avisa quando "Selecionar tudo" parou no limite.
void noteSelectLimit(BuildContext context, int total) {
  if (total > selectAllMax) {
    showSnack(context, context.l10n.analysisSelectedFirst(formatCount(selectAllMax), formatCount(total)));
  }
}

/// "Ordenar" na barra das listas da Análise. [value] null = a ordem própria da lista.
class SortButton extends StatelessWidget {
  const SortButton({super.key, required this.value, required this.onChanged});
  final ItemSort? value;
  final ValueChanged<ItemSort> onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<ItemSort>(
    tooltip: context.l10n.browserSort,
    icon: const LineIcon(Icons.sort_rounded),
    onSelected: onChanged,
    itemBuilder: (_) => [
      for (final s in ItemSort.values) CheckedPopupMenuItem(value: s, checked: s == value, child: Text(s.label)),
    ],
  );
}

/// Ações na base da tela enquanto há seleção (como no ES: Mover para / Excluir). Cresce com a letra.
class SelectionBar extends StatelessWidget {
  const SelectionBar(this.actions, {super.key});
  final List<(IconData, String, VoidCallback)> actions;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainer,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          for (final (icon, label, onTap) in actions)
            Expanded(
              child: TextButton.icon(
                onPressed: onTap,
                icon: LineIcon(icon),
                label: Text(label),
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              ),
            ),
        ],
      ),
    ),
  );
}
