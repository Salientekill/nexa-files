import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/auto_clean_scheduler.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/jobs.dart';
import '../../core/notifications.dart';
import '../../l10n/l10n.dart';
import '../../network/net_util.dart' show networkErrorText;
import '../../network/auto_backup.dart';
import '../../network/server_passwords.dart';
import '../widgets/common.dart';
import '../home/hub_tools.dart';
import '../widgets/folder_picker_page.dart';
import '../widgets/line_icon.dart';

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
      return showSnack(context, context.l10n.netBackupNeedServer);
    }
    final local = await pickFolder(context, title: context.l10n.netBackupPickFolder, start: joinPath(app.home, 'DCIM'));
    if (local == null || !mounted) return;
    final rule = await showDialog<BackupRule>(
      context: context,
      builder: (_) => _RuleDialog(localDir: local),
    );
    if (rule == null) return;
    await _save([...?_rules, rule]);
    await scheduleBackup(rule);
    if (mounted) showSnack(context, context.l10n.netBackupScheduled);
  }

  Future<void> _remove(BackupRule r) async {
    if (!await confirm(context, context.l10n.netBackupRemoveTitle, context.l10n.netBackupRemoveMessage)) return;
    await cancelBackup(r.id);
    await _save([...?_rules?.where((x) => x.id != r.id)]);
  }

  Future<void> _runNow(BackupRule r) async {
    if (_running.containsKey(r.id)) return; // toque duplo não roda dois envios juntos
    final l10n = context.l10n;
    var password = await ServerPasswords.read(r.server);
    if (!mounted) return;
    password ??= await promptText(context, l10n.netPasswordFor(r.server.title), label: l10n.netPassword, obscure: true);
    if (password == null) return;
    setState(() => _running[r.id] = l10n.netConnecting);
    String result;
    var cancelled = false;
    final notice = TaskNotice(l10n.netBackupNoticeTitle(r.server.title), onCancel: () => cancelled = true);
    try {
      result = await runBackup(
        r,
        password: password,
        knownHosts: AppState.instance.knownHosts,
        onProgress: (done, total, name) {
          if (cancelled) throw const JobCancelled(); // interrompe antes do próximo arquivo
          final text = l10n.netProgressOf(done, total, name);
          notice.progress(text, fraction: total == 0 ? null : done / total);
          if (mounted) setState(() => _running[r.id] = text);
        },
      );
      await ServerPasswords.save(r.server, password);
      notice.finish(ok: true, text: result);
    } on JobCancelled {
      result = l10n.netCancelled;
      notice.finish(ok: null);
    } on Object catch (e) {
      result = l10n.netFailedWith(networkErrorText(e));
      notice.finish(ok: false, text: networkErrorText(e));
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
      appBar: AppBar(title: Text(context.l10n.netAutoBackupTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const LineIcon(Icons.add_rounded),
        label: Text(context.l10n.netNewBackup),
      ),
      body: rules == null
          ? const Center(child: CircularProgressIndicator())
          : rules.isEmpty
          ? EmptyState(
              icon: Icons.cloud_upload_rounded,
              title: context.l10n.netNoBackups,
              message: context.l10n.netNoBackupsMessage,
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
                              '${_every(context.l10n, r.everyHours)}${r.wifiOnly ? context.l10n.netWifiOnlySuffix : ''}',
                            ),
                            isThreeLine: true,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              _running[r.id] ??
                                  (r.lastRun == null
                                      ? context.l10n.netNeverRun
                                      : context.l10n.netLastRun(formatDate(r.lastRun!), r.lastResult ?? '')),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          OverflowBar(
                            alignment: MainAxisAlignment.end,
                            children: [
                              TextButton(onPressed: () => _remove(r), child: Text(context.l10n.remove)),
                              FilledButton.tonal(
                                onPressed: _running.containsKey(r.id) ? null : () => _runNow(r),
                                child: Text(context.l10n.netRunNow),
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

  static String _every(AppLocalizations l10n, int h) => switch (h) {
    24 => l10n.netDaily,
    168 => l10n.netWeekly,
    _ => l10n.netEveryHours(h),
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
      title: Text(context.l10n.netNewBackup),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppState.instance.friendlyPath(widget.localDir), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 16),
            DropdownButtonFormField<RemoteServer>(
              initialValue: _server,
              decoration: InputDecoration(labelText: context.l10n.netServer),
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
              decoration: InputDecoration(labelText: context.l10n.netServerFolder),
            ),
            const SizedBox(height: 16),
            SegmentedButton<int>(
              segments: [
                const ButtonSegment(value: 6, label: Text('6 h')),
                ButtonSegment(value: 24, label: Text(context.l10n.netDaily)),
                ButtonSegment(value: 168, label: Text(context.l10n.netWeekly)),
              ],
              selected: {_every},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _every = v.first),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.l10n.netWifiOnly),
              value: _wifi,
              onChanged: (v) => setState(() => _wifi = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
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
          child: Text(context.l10n.save),
        ),
      ],
    );
  }
}
