import 'package:material_ui/material_ui.dart';

import '../../core/app_storage.dart';
import '../../core/format.dart';
import '../../l10n/l10n.dart';
import '../home/hub_tools.dart';
import '../widgets/common.dart';
import 'app_storage_page.dart';
import '../widgets/line_icon.dart';

/// Entrada do "Espaço por app" na Análise (Android): total e os 3 maiores quando há permissão;
/// senão, um convite que abre a página (ela pede a permissão).
class AppStorageCard extends StatefulWidget {
  const AppStorageCard({super.key});

  @override
  State<AppStorageCard> createState() => _AppStorageCardState();
}

class _AppStorageCardState extends State<AppStorageCard> {
  late Future<AppStorageSummary?> _summary = appStorageSummary();

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AppStoragePage()));
    if (mounted) setState(() => _summary = appStorageSummary()); // a permissão pode ter sido concedida lá
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: FutureBuilder<AppStorageSummary?>(
        future: _summary,
        builder: (context, snap) {
          final s = snap.data;
          final badge = IconBadge(Icons.apps_rounded, toolColor('apps'));
          if (s == null) {
            return ListTile(
              leading: badge,
              title: Text(context.l10n.analysisAppStorageSee, style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                snap.connectionState == ConnectionState.waiting
                    ? context.l10n.analysisLoading
                    : context.l10n.analysisAppStorageInvite,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              trailing: const LineIcon(Icons.chevron_right_rounded),
              onTap: _open,
            );
          }
          return InkWell(
            onTap: _open,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
              child: Column(
                children: [
                  ListTile(
                    leading: badge,
                    title: Text(
                      context.l10n.analysisAppsUse(formatBytes(s.total)),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(context.l10n.analysisTheLargest, style: TextStyle(color: scheme.onSurfaceVariant)),
                    trailing: const LineIcon(Icons.chevron_right_rounded),
                  ),
                  for (final a in s.top)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(72, 4, 24, 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          Text(formatBytes(a.total), style: const TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
