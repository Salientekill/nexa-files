import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../network/folder_sync.dart';
import '../../network/remote_fs.dart';
import '../browser/browser_controller.dart';
import '../widgets/common.dart';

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
      title: const Text('Sincronizar pastas'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.phone_android_rounded),
            title: Text(AppState.instance.friendlyPath(widget.localDir)),
            subtitle: const Text('Pasta aberta em Arquivos'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.dns_rounded),
            title: Text(widget.remoteDir),
            subtitle: const Text('Pasta atual do servidor'),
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
          Text('Copia só o que falta do outro lado. Nada é apagado nem sobrescrito.', style: muted),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, _mode), child: const Text('Comparar')),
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
  String _status = 'Comparando as pastas…';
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
      setState(() {
        _plan = plan;
        _remoteDirs = dirs;
        _status = plan.isEmpty
            ? 'Tudo em dia: nada a copiar.'
            : [
                if (plan.upload.isNotEmpty) '${formatCount(plan.upload.length)} para enviar',
                if (plan.download.isNotEmpty) '${formatCount(plan.download.length)} para baixar',
              ].join(' e ');
        if (plan.conflicts.isNotEmpty) {
          _status += '\n${formatCount(plan.conflicts.length)} com tamanho diferente nos dois lados (mantidos).';
        }
        _finished = plan.isEmpty;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _status = 'Falha ao comparar: $e';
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
          ? 'Sincronização concluída.'
          : 'Concluída com ${plural(failed.length, 'falha', 'falhas')}: ${failed.take(3).join(', ')}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _plan == null && !_finished;
    return AlertDialog(
      title: const Text('Sincronizar pastas'),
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
          TextButton(onPressed: () => Navigator.pop(context), child: Text(_finished ? 'Fechar' : 'Cancelar')),
        if (!_running && !_finished && _plan != null) FilledButton(onPressed: _run, child: const Text('Sincronizar')),
      ],
    );
  }
}
