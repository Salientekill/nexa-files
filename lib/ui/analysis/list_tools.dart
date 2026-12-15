import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../l10n/l10n.dart';

/// "Ordenar" na barra das listas da Análise. [value] null = a ordem própria da lista.
class SortButton extends StatelessWidget {
  const SortButton({super.key, required this.value, required this.onChanged});
  final ItemSort? value;
  final ValueChanged<ItemSort> onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<ItemSort>(
    tooltip: context.l10n.browserSort,
    icon: const Icon(Icons.sort_rounded),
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
                icon: Icon(icon),
                label: Text(label),
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              ),
            ),
        ],
      ),
    ),
  );
}
