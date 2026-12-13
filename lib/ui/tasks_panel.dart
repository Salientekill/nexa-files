import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/transfer.dart';
import '../l10n/l10n.dart';

/// Cartões flutuantes com o progresso de cópias/movimentações em andamento.
class TasksPanel extends StatelessWidget {
  const TasksPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        if (app.tasks.isEmpty) return const SizedBox.shrink();
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [for (final t in app.tasks) _TaskCard(task: t)],
            ),
          ),
        );
      },
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task});
  final TransferTask task;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, title) = switch (task.state) {
      TransferState.measuring => (Icons.hourglass_top_rounded, context.l10n.uiTaskPreparing),
      TransferState.running => (task.move ? Icons.drive_file_move_rounded : Icons.copy_rounded, task.title),
      TransferState.done => (
        Icons.check_circle_rounded,
        task.move ? context.l10n.uiTaskMoved : context.l10n.uiTaskCopied,
      ),
      TransferState.failed => (Icons.error_rounded, context.l10n.uiTaskFailed),
      TransferState.cancelled => (Icons.cancel_rounded, context.l10n.uiTaskCancelled),
    };
    final subtitle = task.errors.isNotEmpty
        ? task.errors.first
        : '${context.l10n.uiProgress(formatBytes(task.doneBytes), formatBytes(task.totalBytes))}'
              '${task.current.isNotEmpty && !task.finished ? ' • ${task.current}' : ''}';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: scheme.inverseSurface,
        elevation: 6,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(icon, color: scheme.onInverseSurface),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(color: scheme.onInverseSurface, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: scheme.onInverseSurface.withValues(alpha: .75), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: task.finished ? () => AppState.instance.dismissTask(task) : task.cancel,
                    child: Text(
                      task.finished ? context.l10n.ok : context.l10n.cancel,
                      style: TextStyle(color: scheme.inversePrimary),
                    ),
                  ),
                ],
              ),
              if (!task.finished) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: task.state == TransferState.measuring ? null : task.progress,
                  color: scheme.inversePrimary,
                  backgroundColor: scheme.onInverseSurface.withValues(alpha: .2),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
