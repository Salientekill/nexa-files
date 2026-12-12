import 'package:material_ui/material_ui.dart';

import '../../core/storage_index_service.dart';
import '../widgets/common.dart';

/// "analisado há 5 min": idade do índice de armazenamento.
String analyzedAgo(DateTime at, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(at);
  if (d.inMinutes < 1) return 'analisado agora';
  if (d.inHours < 1) return 'analisado há ${d.inMinutes} min';
  if (d.inDays < 1) return 'analisado há ${d.inHours} h';
  return 'analisado há ${plural(d.inDays, 'dia', 'dias')}';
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
          tooltip: at == null ? 'Atualizar' : 'Atualizar • ${analyzedAgo(at)}',
          icon: const Icon(Icons.refresh_rounded),
          onSelected: (incremental) => s
              .refresh(path, incremental: incremental)
              .then(
                (_) {},
                onError: (Object e) {
                  if (context.mounted) showSnack(context, 'Falha na análise: $e');
                },
              ),
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: true,
              child: ListTile(
                leading: Icon(Icons.update_rounded),
                title: Text('Atualizar'),
                subtitle: Text('Só as pastas que mudaram'),
              ),
            ),
            PopupMenuItem(
              value: false,
              child: ListTile(
                leading: Icon(Icons.restart_alt_rounded),
                title: Text('Analisar tudo de novo'),
                subtitle: Text('Varredura completa'),
              ),
            ),
          ],
        );
      },
    );
  }
}
