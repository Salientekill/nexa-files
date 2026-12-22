import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart' hide ClipboardData;
import '../../core/downloader.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/notifications.dart';
import '../browser/entry_actions.dart';
import '../home/hub_tools.dart';
import '../shell.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';

/// Pasta de downloads das configurações (padrão: Download/ do armazenamento principal).
String downloadDir() => configuredDir(AppState.instance.settings.downloadDir, joinPath(primaryRoot(), 'Download'));

/// Começa a baixar [uri] para a pasta de downloads; o progresso aparece no Downloader.
void startDownload(Uri uri, {String? dir, String? name}) =>
    _enqueue(DownloadTask(uri, dir ?? downloadDir(), fileName: name));

void _enqueue(DownloadTask task) {
  downloads.value = [task, ...downloads.value];
  notifyDownload(task);
  task.run();
}

/// Baixa arquivos de um link para a pasta de downloads, com progresso e cancelamento.
class DownloaderPage extends StatefulWidget {
  const DownloaderPage({super.key});

  @override
  State<DownloaderPage> createState() => _DownloaderPageState();
}

class _DownloaderPageState extends State<DownloaderPage> {
  final _url = TextEditingController();
  final _name = TextEditingController();
  String _dir = downloadDir();
  String? _error;

  @override
  void initState() {
    super.initState();
    // Link já copiado? Sugere colar.
    Clipboard.getData(Clipboard.kTextPlain).then((d) {
      final text = d?.text ?? '';
      if (mounted && _url.text.isEmpty && DownloadTask.parse(text) != null) setState(() => _url.text = text.trim());
    });
  }

  @override
  void dispose() {
    _url.dispose();
    _name.dispose();
    super.dispose();
  }

  void _start() {
    final uri = DownloadTask.parse(_url.text);
    if (uri == null) return setState(() => _error = context.l10n.toolsUrlInvalid);
    final name = _name.text.trim();
    final nameError = name.isEmpty ? null : validateName(name);
    if (nameError != null) return setState(() => _error = nameError);
    startDownload(uri, dir: _dir, name: name.isEmpty ? null : name);
    setState(() {
      _error = null;
      _url.clear();
      _name.clear();
    });
  }

  Future<void> _pickDir() async {
    final dir = await pickFolder(context, title: context.l10n.toolsSaveDownloadsTo, start: _dir);
    if (dir != null && mounted) setState(() => _dir = dir);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Downloader')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            hintText: context.l10n.toolsUrlHint,
            prefixIcon: const LineIcon(Icons.link_rounded),
            errorText: _error,
          ),
          onSubmitted: (_) => _start(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          decoration: InputDecoration(
            hintText: context.l10n.toolsFileNameHint,
            prefixIcon: const LineIcon(Icons.drive_file_rename_outline_rounded),
          ),
          onSubmitted: (_) => _start(),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: FileIcon(path: _dir, isDir: true, size: 36),
            title: Text(context.l10n.toolsDestination),
            subtitle: Text(AppState.instance.friendlyPath(_dir), maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: TextButton(onPressed: _pickDir, child: Text(context.l10n.toolsChange)),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _start,
          icon: const LineIcon(Icons.download_rounded),
          label: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(context.l10n.toolsDownloadTo(AppState.instance.displayName(_dir))),
          ),
        ),
        const SectionHeader('Downloads'),
        ValueListenableBuilder<List<DownloadTask>>(
          valueListenable: downloads,
          builder: (context, list, _) => list.isEmpty
              ? Card(
                  child: ListTile(
                    leading: const LineIcon(Icons.inbox_rounded),
                    title: Text(context.l10n.toolsNoDownloads),
                  ),
                )
              : Column(children: [for (final t in list) _DownloadTile(task: t)]),
        ),
      ],
    ),
  );
}

class _DownloadTile extends StatelessWidget {
  const _DownloadTile({required this.task});
  final DownloadTask task;

  Future<void> _menu(BuildContext context, String v) async {
    switch (v) {
      case 'open':
        openExternally(context, task.path!);
      case 'again':
        _enqueue(task.again());
      case 'url':
        await Clipboard.setData(ClipboardData(text: task.url.toString()));
        if (context.mounted) showSnack(context, context.l10n.toolsLinkCopied);
      case 'folder':
        Navigator.of(context).popUntil((r) => r.isFirst);
        Nav.instance.openFolder(task.dir);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: task,
    builder: (context, _) {
      final name = task.name.isEmpty ? task.url.host : task.name;
      final l10n = context.l10n;
      final status = switch (task.state) {
        DownloadState.running =>
          task.total == null
              ? formatBytes(task.received)
              : l10n.toolsDownloadProgress(formatBytes(task.received), formatBytes(task.total!)),
        DownloadState.done => l10n.toolsDownloadDone(formatBytes(task.received)),
        DownloadState.failed => l10n.toolsDownloadFailed('${task.error}'),
        DownloadState.cancelled => l10n.toolsDownloadCanceled,
      };
      return Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          leading: FileIcon(path: name, isDir: false, size: 40, local: false),
          title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(status, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (task.state == DownloadState.running) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(value: task.progress),
              ],
            ],
          ),
          onTap: task.state == DownloadState.done ? () => openExternally(context, task.path!) : null,
          trailing: task.state == DownloadState.running
              ? IconButton(tooltip: l10n.cancel, icon: const LineIcon(Icons.close_rounded), onPressed: task.cancel)
              : PopupMenuButton<String>(
                  tooltip: l10n.toolsDownloadOptions,
                  onSelected: (v) => _menu(context, v),
                  itemBuilder: (_) => [
                    if (task.state == DownloadState.done) PopupMenuItem(value: 'open', child: Text(l10n.open)),
                    PopupMenuItem(value: 'again', child: Text(l10n.toolsDownloadAgain)),
                    PopupMenuItem(value: 'url', child: Text(l10n.toolsCopyLink)),
                    PopupMenuItem(value: 'folder', child: Text(l10n.openFolder)),
                  ],
                ),
        ),
      );
    },
  );
}
