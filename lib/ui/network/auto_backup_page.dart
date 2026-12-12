import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/auto_clean_scheduler.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/jobs.dart';
import '../../core/notifications.dart';
import '../../network/auto_backup.dart';
import '../../network/server_passwords.dart';
import '../widgets/common.dart';
import '../home/hub_tools.dart';
import '../widgets/folder_picker_page.dart';

/// Backup automático: pastas do aparelho enviadas sozinhas para um servidor salvo.
class AutoBackupPage extends StatefulWidget {
  const AutoBackupPage({super.key});

  @override
  State<AutoBackupPage> createState() => _AutoBackupPageState();
}

class _AutoBackupPageState extends State<AutoBackupPage> {
  List<BackupRule>? _rules;
  final _running = <String, String>{}; // id -> progresso

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rules = await (await backupStore()).load();
    if (mounted) setState(() => _rules = rules);
  }

  Future<void> _save(List<BackupRule> rules) async {
    await (await backupStore()).save(rules);
    if (mounted) setState(() => _rules = rules);
  }

  Future<void> _add() async {
    final app = AppState.instance;
    if (app.servers.isEmpty) {
      return showSnack(context, 'Cadastre um servidor em Rede primeiro (SFTP, WebDAV, S3…).');
    }
    final local = await pickFolder(context, title: 'Pasta para fazer backup', start: joinPath(app.home, 'DCIM'));
    if (local == null || !mounted) return;
    final rule = await showDialog<BackupRule>(
      context: context,
      builder: (_) => _RuleDialog(localDir: local),
    );
    if (rule == null) return;
    await _save([...?_rules, rule]);
    await scheduleBackup(rule);
    if (mounted) showSnack(context, 'Backup agendado');
  }

  Future<void> _remove(BackupRule r) async {
    if (!await confirm(context, 'Remover este backup?', 'Os arquivos já enviados continuam no servidor.')) return;
    await cancelBackup(r.id);
    await _save([...?_rules?.where((x) => x.id != r.id)]);
  }

  Future<void> _runNow(BackupRule r) async {
    if (_running.containsKey(r.id)) return; // toque duplo não roda dois envios juntos
    var password = await ServerPasswords.read(r.server);
    if (!mounted) return;
    password ??= await promptText(context, 'Senha de ${r.server.title}', label: 'Senha', obscure: true);
    if (password == null) return;
    setState(() => _running[r.id] = 'Conectando…');
    String result;
    var cancelled = false;
    final notice = TaskNotice('Backup: ${r.server.title}', onCancel: () => cancelled = true);
    try {
      result = await runBackup(
        r,
        password: password,
        knownHosts: AppState.instance.knownHosts,
        onProgress: (done, total, name) {
          if (cancelled) throw const JobCancelled(); // interrompe antes do próximo arquivo
          notice.progress('$done de $total • $name', fraction: total == 0 ? null : done / total);
          if (mounted) setState(() => _running[r.id] = '$done de $total • $name');
        },
      );
      await ServerPasswords.save(r.server, password);
      notice.finish(ok: true, text: result);
    } on JobCancelled {
      result = 'Cancelado';
      notice.finish(ok: null);
    } on Object catch (e) {
      result = 'Falhou: $e';
      notice.finish(ok: false, text: '$e');
    }
    final updated = r.withResult(DateTime.now(), result);
    await (await backupStore()).update(updated);
    _running.remove(r.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final rules = _rules;
    return Scaffold(
      appBar: AppBar(title: const Text('Backup automático')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo backup'),
      ),
      body: rules == null
          ? const Center(child: CircularProgressIndicator())
          : rules.isEmpty
          ? const EmptyState(
              icon: Icons.cloud_upload_rounded,
              title: 'Nenhum backup ainda',
              message:
                  'Envie fotos, vídeos ou documentos sozinho para um servidor seu. '
                  'Só manda o que ainda não está lá e nunca apaga nada.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                for (final r in rules)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                            leading: IconBadge(Icons.cloud_upload_rounded, toolColor('backup')),
                            title: Text(AppState.instance.friendlyPath(r.localDir)),
                            subtitle: Text(
                              '→ ${r.server.title}${r.remoteDir}\n'
                              '${_every(r.everyHours)}${r.wifiOnly ? ' • só no Wi-Fi' : ''}',
                            ),
                            isThreeLine: true,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              _running[r.id] ??
                                  (r.lastRun == null
                                      ? 'Ainda não rodou'
                                      : 'Última: ${formatDate(r.lastRun!)} • ${r.lastResult ?? ''}'),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          OverflowBar(
                            alignment: MainAxisAlignment.end,
                            children: [
                              TextButton(onPressed: () => _remove(r), child: const Text('Remover')),
                              FilledButton.tonal(
                                onPressed: _running.containsKey(r.id) ? null : () => _runNow(r),
                                child: const Text('Fazer agora'),
                              ),
                              const SizedBox(width: 8),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  static String _every(int h) => switch (h) {
    24 => 'Diário',
    168 => 'Semanal',
    _ => 'A cada $h h',
  };
}

class _RuleDialog extends StatefulWidget {
  const _RuleDialog({required this.localDir});
  final String localDir;

  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  late RemoteServer _server = AppState.instance.servers.first;
  late final _remote = TextEditingController(text: '/Nexa Backup/${baseName(widget.localDir)}');
  int _every = 24;
  bool _wifi = true;

  @override
  Widget build(BuildContext context) {
    final servers = AppState.instance.servers;
    return AlertDialog(
      title: const Text('Novo backup'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppState.instance.friendlyPath(widget.localDir), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 16),
            DropdownButtonFormField<RemoteServer>(
              initialValue: _server,
              decoration: const InputDecoration(labelText: 'Servidor'),
              isExpanded: true,
              items: [
                for (final s in servers)
                  DropdownMenuItem(
                    value: s,
                    child: Text(s.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (s) => setState(() => _server = s ?? _server),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _remote,
              decoration: const InputDecoration(labelText: 'Pasta no servidor'),
            ),
            const SizedBox(height: 16),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 6, label: Text('6 h')),
                ButtonSegment(value: 24, label: Text('Diário')),
                ButtonSegment(value: 168, label: Text('Semanal')),
              ],
              selected: {_every},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _every = v.first),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Só no Wi-Fi'),
              value: _wifi,
              onChanged: (v) => setState(() => _wifi = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            final remote = _remote.text.trim();
            Navigator.pop(
              context,
              BackupRule(
                id: '${DateTime.now().millisecondsSinceEpoch}${Random().nextInt(999)}',
                localDir: widget.localDir,
                server: _server,
                remoteDir: remote.startsWith('/') ? remote : '/$remote',
                everyHours: _every,
                wifiOnly: _wifi,
              ),
            );
          },
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
