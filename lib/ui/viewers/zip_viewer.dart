import 'package:material_ui/material_ui.dart';

import '../../core/archive_ops.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../browser/entry_actions.dart';
import '../widgets/common.dart';

/// Mostra o conteúdo de um ZIP sem extrair, com botão para extrair tudo.
class ZipViewer extends StatefulWidget {
  const ZipViewer({super.key, required this.path});
  final String path;

  @override
  State<ZipViewer> createState() => _ZipViewerState();
}

class _ZipViewerState extends State<ZipViewer> {
  late final Future<List<ZipEntryInfo>> _entries = listZipJob(widget.path).result;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(baseName(widget.path), style: const TextStyle(fontSize: 18))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await extractFlow(context, widget.path);
          if (context.mounted) Navigator.pop(context);
        },
        icon: const Icon(Icons.unarchive_rounded),
        label: const Text('Extrair tudo'),
      ),
      body: FutureBuilder<List<ZipEntryInfo>>(
        future: _entries,
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.folder_zip_rounded,
              title: 'ZIP inválido ou protegido',
              message: '${snap.error}',
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final files = snap.data!.where((e) => !e.isDir).toList();
          final total = files.fold<int>(0, (s, e) => s + e.size);
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: files.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return ListTile(
                  title: Text('${formatCount(files.length)} arquivo(s) • ${formatBytes(total)} descompactado'),
                );
              }
              final e = files[i - 1];
              return ListTile(
                leading: FileIcon(path: e.name, isDir: false, size: 40),
                title: Text(baseName(e.name), maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(formatBytes(e.size)),
              );
            },
          );
        },
      ),
    );
  }
}
