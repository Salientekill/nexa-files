import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/transfer.dart';
import '../l10n/l10n.dart';
import '../network/remote_transfer.dart';
import 'widgets/line_icon.dart';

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
              children: [for (final t in app.tasks) _TaskCard(key: ObjectKey(t), task: t)],
            ),
          ),
        );
      },
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({super.key, required this.task});
  final TransferTask task;

  // O progresso avisa só o cartão: o estado do app avisa quando a tarefa muda de fase.
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: task, builder: _card);

  Widget _card(BuildContext context, Widget? _) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, title) = switch (task.state) {
      TransferState.measuring => (Icons.hourglass_top_rounded, context.l10n.uiTaskPreparing),
      TransferState.running => (
        switch (task) {
          RemoteTransferTask(isUpload: true) => Icons.upload_rounded,
          RemoteTransferTask() => Icons.download_rounded,
          _ => task.move ? Icons.drive_file_move_rounded : Icons.copy_rounded,
        },
        task.title,
      ),
      TransferState.done => (
        Icons.check_circle_rounded,
        switch (task) {
          RemoteTransferTask(isUpload: true) => context.l10n.uiTaskUploaded,
          RemoteTransferTask() => context.l10n.uiTaskDownloaded,
          _ when task.undoing => context.l10n.uiTaskUndone,
          _ => task.move ? context.l10n.uiTaskMoved : context.l10n.uiTaskCopied,
        },
      ),
      TransferState.failed => (Icons.error_rounded, context.l10n.uiTaskFailed),
      TransferState.cancelled => (Icons.cancel_rounded, context.l10n.uiTaskCancelled),
    };
    final subtitle = task.errors.isNotEmpty
        ? task.errors.first
        : '${task.progressText}'
              '${task.current.isNotEmpty && !task.finished ? ' · ${task.current}' : ''}';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: scheme.brightness == Brightness.dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLowest,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  LineIcon(icon, color: scheme.onSurface),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (task case final RemoteTransferTask t when t.canRetry)
                    TextButton(
                      onPressed: () {
                        AppState.instance.dismissTask(t);
                        AppState.instance.startTask(t.retry());
                      },
                      child: Text(context.l10n.retry, style: TextStyle(color: scheme.primary)),
                    ),
                  if (task.undoable)
                    TextButton(
                      onPressed: () {
                        AppState.instance.dismissTask(task);
                        AppState.instance.startTask(TransferTask.undo(task));
                      },
                      child: Text(context.l10n.viewerUndo, style: TextStyle(color: scheme.primary)),
                    ),
                  TextButton(
                    onPressed: task.finished ? () => AppState.instance.dismissTask(task) : task.cancel,
                    child: Text(
                      task.finished ? context.l10n.ok : context.l10n.cancel,
                      style: TextStyle(color: scheme.primary),
                    ),
                  ),
                ],
              ),
              if (!task.finished) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: task.state == TransferState.measuring ? null : task.progress,
                  color: scheme.primary,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
