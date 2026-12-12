import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/downloader.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../browser/entry_actions.dart';
import '../home/hub_tools.dart';
import '../widgets/common.dart';

/// Pasta de downloads das configurações (padrão: Download/ do armazenamento principal).
String downloadDir() => configuredDir(AppState.instance.settings.downloadDir, joinPath(primaryRoot(), 'Download'));

/// Começa a baixar [uri] para a pasta de downloads; o progresso aparece no Downloader.
void startDownload(Uri uri) {
  final task = DownloadTask(uri, downloadDir());
  downloads.value = [task, ...downloads.value];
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
    super.dispose();
  }

  void _start() {
    final uri = DownloadTask.parse(_url.text);
    if (uri == null) return setState(() => _error = 'Digite um link http:// ou https://');
    startDownload(uri);
    setState(() {
      _error = null;
      _url.clear();
    });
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
            hintText: 'https://exemplo.com/arquivo.zip',
            prefixIcon: const Icon(Icons.link_rounded),
            errorText: _error,
          ),
          onSubmitted: (_) => _start(),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _start,
          icon: const Icon(Icons.download_rounded),
          label: Padding(
            padding: const EdgeInsets.all(12),
            child: Text('Baixar para ${AppState.instance.displayName(downloadDir())}'),
          ),
        ),
        const SectionHeader('Downloads'),
        ValueListenableBuilder<List<DownloadTask>>(
          valueListenable: downloads,
          builder: (context, list, _) => list.isEmpty
              ? const Card(
                  child: ListTile(leading: Icon(Icons.inbox_rounded), title: Text('Nenhum download ainda')),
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: task,
    builder: (context, _) {
      final name = task.name.isEmpty ? task.url.host : task.name;
      final status = switch (task.state) {
        DownloadState.running =>
          '${formatBytes(task.received)}${task.total != null ? ' de ${formatBytes(task.total!)}' : ''}',
        DownloadState.done => 'Concluído • ${formatBytes(task.received)}',
        DownloadState.failed => 'Falhou: ${task.error}',
        DownloadState.cancelled => 'Cancelado',
      };
      return Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          leading: FileIcon(path: name, isDir: false, size: 40),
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
          trailing: switch (task.state) {
            DownloadState.running => IconButton(
              tooltip: 'Cancelar',
              icon: const Icon(Icons.close_rounded),
              onPressed: task.cancel,
            ),
            DownloadState.done => IconButton(
              tooltip: 'Abrir',
              icon: const Icon(Icons.open_in_new_rounded),
              onPressed: () => openExternally(context, task.path!),
            ),
            _ => null,
          },
        ),
      );
    },
  );
}
