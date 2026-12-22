import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

/// As últimas buscas, no lugar dos resultados enquanto nada foi digitado. Tocar repete; o X tira uma.
class RecentSearches extends StatelessWidget {
  const RecentSearches({super.key, required this.onPick});
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.instance,
    builder: (context, _) {
      final app = AppState.instance, l = context.l10n;
      if (app.recentSearches.isEmpty) {
        return EmptyState(icon: Icons.search_rounded, title: l.searchStart, message: l.searchStartHint);
      }
      final muted = Theme.of(context).colorScheme.onSurfaceVariant;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 4, 24),
        children: [
          SectionHeader(
            l.searchRecent,
            trailing: TextButton(onPressed: app.clearSearches, child: Text(l.clear)),
          ),
          for (final q in app.recentSearches)
            LineRow(
              icon: LineIcon(Icons.history_rounded, size: 20, color: muted),
              title: q,
              trailing: IconButton(
                tooltip: l.searchForget(q),
                icon: LineIcon(Icons.close_rounded, size: 18, color: muted),
                onPressed: () => app.removeSearch(q),
              ),
              onTap: () => onPick(q),
            ),
        ],
      );
    },
  );
}

/// As últimas buscas numa fileira, para a busca dentro de uma pasta.
class RecentSearchChips extends StatelessWidget {
  const RecentSearchChips({super.key, required this.onPick});
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        for (final q in AppState.instance.recentSearches)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: ActionChip(
                avatar: const LineIcon(Icons.history_rounded, size: 16),
                label: Text(q),
                onPressed: () => onPick(q),
              ),
            ),
          ),
      ],
    ),
  );
}
