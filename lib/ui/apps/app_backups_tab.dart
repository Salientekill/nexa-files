import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/apps.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

/// Aba "Backups" dos Apps: APKs salvos na pasta de backup, com instalar e excluir. Recarrega ao
/// voltar para a aba (o TabBarView recria a página).
class AppBackupsTab extends StatefulWidget {
  const AppBackupsTab({super.key, this.query = ''});
  final String query;

  @override
  State<AppBackupsTab> createState() => _AppBackupsTabState();
}

class _AppBackupsTabState extends State<AppBackupsTab> {
  List<(File, FileStat)> _files = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final files = [for (final f in listAppBackups(appBackupPath()).whereType<File>()) (f, await f.stat())];
    if (mounted) setState(() => _files = files);
  }

  Future<void> _install(File f) async {
    try {
      await installApk(f.path);
    } on PlatformException catch (e) {
      if (mounted) showSnack(context, context.l10n.appsCannotInstall('${e.message}'));
    }
  }

  Future<void> _delete(File f) async {
    if ((await deleteFlow(context, [f.path])).isNotEmpty) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.query.toLowerCase();
    final files = _files.where((e) => baseName(e.$1.path).toLowerCase().contains(q)).toList();
    final dir = AppState.instance.friendlyPath(appBackupPath());
    if (files.isEmpty) {
      return EmptyState(
        icon: Icons.save_alt_rounded,
        title: context.l10n.appsNoBackups,
        message: context.l10n.appsNoBackupsHint(dir),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 32),
        itemCount: files.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(context.l10n.appsBackupsIn(files.length, dir), style: Theme.of(context).textTheme.titleSmall),
            );
          }
          final (f, st) = files[i - 1];
          // .apks (app em partes) precisa de um instalador de split APKs: só .apk instala direto.
          final installable = f.path.toLowerCase().endsWith('.apk');
          return ListTile(
            leading: FileIcon(path: f.path, isDir: false),
            title: Text(baseName(f.path), maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${formatBytes(st.size)} • ${formatRelativeDate(st.modified)}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (installable)
                  IconButton(
                    tooltip: context.l10n.appsInstall,
                    icon: const LineIcon(Icons.install_mobile_rounded),
                    onPressed: () => _install(f),
                  ),
                IconButton(
                  tooltip: context.l10n.delete,
                  icon: const LineIcon(Icons.delete_outline_rounded),
                  onPressed: () => _delete(f),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
