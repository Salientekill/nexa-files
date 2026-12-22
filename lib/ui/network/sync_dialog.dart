import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../l10n/l10n.dart';
import '../../network/folder_sync.dart';
import '../../network/remote_fs.dart';
import '../browser/browser_controller.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// Sincroniza a pasta aberta em Arquivos com [remoteDir]: compara, mostra o plano e copia o que falta.
Future<void> syncFlow(BuildContext context, RemoteFs fs, String remoteDir) async {
  final localDir = BrowserController.instance.tab.path;
  final mode = await showDialog<SyncMode>(
    context: context,
    builder: (_) => _ModeDialog(localDir: localDir, remoteDir: remoteDir),
  );
  if (mode == null || !context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SyncProgress(fs: fs, localDir: localDir, remoteDir: remoteDir, mode: mode),
  );
  BrowserController.instance.refresh();
}

class _ModeDialog extends StatefulWidget {
  const _ModeDialog({required this.localDir, required this.remoteDir});
  final String localDir, remoteDir;

  @override
  State<_ModeDialog> createState() => _ModeDialogState();
}

class _ModeDialogState extends State<_ModeDialog> {
  SyncMode _mode = SyncMode.upload;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return AlertDialog(
      title: Text(context.l10n.netSyncTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const LineIcon(Icons.phone_android_rounded),
            title: Text(AppState.instance.friendlyPath(widget.localDir)),
            subtitle: Text(context.l10n.netSyncLocalHint),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const LineIcon(Icons.dns_rounded),
            title: Text(widget.remoteDir),
            subtitle: Text(context.l10n.netSyncRemoteHint),
          ),
          RadioGroup<SyncMode>(
            groupValue: _mode,
            onChanged: (v) => setState(() => _mode = v!),
            child: Column(
              children: [
                for (final m in SyncMode.values)
                  RadioListTile<SyncMode>(contentPadding: EdgeInsets.zero, value: m, title: Text(m.label)),
              ],
            ),
          ),
          Text(context.l10n.netSyncNote, style: muted),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
        FilledButton(onPressed: () => Navigator.pop(context, _mode), child: Text(context.l10n.netCompare)),
      ],
    );
  }
}

class _SyncProgress extends StatefulWidget {
  const _SyncProgress({required this.fs, required this.localDir, required this.remoteDir, required this.mode});
  final RemoteFs fs;
  final String localDir, remoteDir;
  final SyncMode mode;

  @override
  State<_SyncProgress> createState() => _SyncProgressState();
}

class _SyncProgressState extends State<_SyncProgress> {
  String _status = currentL10n.netSyncComparing;
  SyncPlan? _plan;
  Set<String> _remoteDirs = const {};
  double? _progress;
  bool _running = false, _finished = false;

  @override
  void initState() {
    super.initState();
    _compare();
  }

  Future<void> _compare() async {
    try {
      final local = await listLocalTree(widget.localDir);
      final (remote, dirs) = await listRemoteTree(widget.fs, widget.remoteDir);
      final plan = planSync(local, remote, widget.mode);
      if (!mounted) return;
      final l10n = context.l10n;
      setState(() {
        _plan = plan;
        _remoteDirs = dirs;
        _status = plan.isEmpty
            ? l10n.netSyncUpToDate
            : [
                if (plan.upload.isNotEmpty) l10n.netSyncToUpload(plan.upload.length),
                if (plan.download.isNotEmpty) l10n.netSyncToDownload(plan.download.length),
              ].join(l10n.netAndSeparator);
        if (plan.conflicts.isNotEmpty) {
          _status += '\n${l10n.netSyncConflicts(plan.conflicts.length)}';
        }
        _finished = plan.isEmpty;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _status = context.l10n.netSyncCompareFailed(describeError(e));
        _finished = true;
      });
    }
  }

  Future<void> _run() async {
    setState(() => _running = true);
    final failed = await runSync(widget.fs, widget.localDir, widget.remoteDir, _plan!, _remoteDirs, (done, total, cur) {
      if (!mounted) return;
      setState(() {
        _progress = total == 0 ? 1 : done / total;
        _status = cur;
      });
    });
    if (!mounted) return;
    setState(() {
      _running = false;
      _finished = true;
      _status = failed.isEmpty
          ? context.l10n.netSyncDone
          : context.l10n.netSyncDoneWithFailures(failed.length, failed.take(3).join(', '));
    });
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _plan == null && !_finished;
    return AlertDialog(
      title: Text(context.l10n.netSyncTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (waiting || _running) ...[LinearProgressIndicator(value: _progress), const SizedBox(height: 12)],
          Text(_status, maxLines: 4, overflow: TextOverflow.ellipsis),
        ],
      ),
      actions: [
        if (!_running)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_finished ? context.l10n.close : context.l10n.cancel),
          ),
        if (!_running && !_finished && _plan != null) FilledButton(onPressed: _run, child: Text(context.l10n.netSync)),
      ],
    );
  }
}
