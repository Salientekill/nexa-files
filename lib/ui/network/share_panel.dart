import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

/// Cartão de ligar/parar um servidor deste aparelho (navegador, FTP): parado, diz o que faz; ligado, mostra
/// [details] (endereço, QR, senha).
class SharePanel extends StatelessWidget {
  const SharePanel({
    super.key,
    required this.icon,
    required this.color,
    required this.intro,
    required this.details,
    required this.startLabel,
    required this.stopLabel,
    required this.onToggle,
    this.error,
  });
  final IconData icon;
  final Color color;
  final String intro;
  final List<Widget>? details; // null = parado
  final String startLabel, stopLabel;
  final VoidCallback? onToggle; // null = ligando
  final String? error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final running = details != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (!running) ...[
              IconBadge(icon, color, size: 72),
              const SizedBox(height: 16),
              Text(intro, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            ] else
              ...details!,
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error!,
                style: TextStyle(color: scheme.error),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onToggle,
                style: running
                    ? FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError)
                    : null,
                icon: LineIcon(running ? Icons.stop_rounded : Icons.play_arrow_rounded),
                label: Padding(padding: const EdgeInsets.all(14), child: Text(running ? stopLabel : startLabel)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Qual pasta o servidor mostra, com "Alterar" enquanto ele está parado.
class SharedFolderTile extends StatelessWidget {
  const SharedFolderTile({super.key, required this.path, required this.onChange});
  final String path;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const LineIcon(Icons.folder_rounded),
      title: Text(context.l10n.netSharedFolder),
      subtitle: Text(AppState.instance.friendlyPath(path), maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: TextButton(onPressed: onChange, child: Text(context.l10n.netChange)),
    ),
  );
}
