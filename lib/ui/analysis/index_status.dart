import 'package:material_ui/material_ui.dart';

import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import '../widgets/error_text.dart';

/// "analisado há 5 min": idade do índice de armazenamento.
String analyzedAgo(DateTime at, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(at);
  final l = currentL10n;
  if (d.inMinutes < 1) return l.analysisAnalyzedNow;
  if (d.inHours < 1) return l.analysisAnalyzedMinutes(d.inMinutes);
  if (d.inDays < 1) return l.analysisAnalyzedHours(d.inHours);
  return l.analysisAnalyzedDays(d.inDays);
}

/// Ação da barra: atualiza só o que mudou ou refaz a análise inteira. Gira enquanto trabalha.
class IndexRefreshButton extends StatelessWidget {
  const IndexRefreshButton({super.key, required this.path});
  final String path;

  @override
  Widget build(BuildContext context) {
    final s = StorageIndexService.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        if (s.isBusy(path)) {
          return const Padding(
            padding: EdgeInsets.all(14),
            child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
          );
        }
        final at = s.lastScan(path);
        return PopupMenuButton<bool>(
          tooltip: at == null ? context.l10n.refresh : '${context.l10n.refresh} · ${analyzedAgo(at)}',
          icon: const LineIcon(Icons.refresh_rounded, size: 22),
          onSelected: (incremental) => s
              .refresh(path, incremental: incremental)
              .then(
                (_) {},
                onError: (Object e) {
                  if (context.mounted) showSnack(context, context.l10n.analysisScanFailed(describeError(e)));
                },
              ),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: true,
              child: ListTile(
                leading: const LineIcon(Icons.update_rounded),
                title: Text(context.l10n.refresh),
                subtitle: Text(context.l10n.analysisRefreshIncrementalHint),
              ),
            ),
            PopupMenuItem(
              value: false,
              child: ListTile(
                leading: const LineIcon(Icons.restart_alt_rounded),
                title: Text(context.l10n.analysisRescanAll),
                subtitle: Text(context.l10n.analysisRescanAllHint),
              ),
            ),
          ],
        );
      },
    );
  }
}
