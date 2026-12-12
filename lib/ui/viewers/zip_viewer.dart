import 'package:material_ui/material_ui.dart';

import '../../core/archive_ops.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../browser/entry_actions.dart';
import '../widgets/common.dart';

/// Mostra o conteúdo de um compactado (ZIP, 7z, RAR, TAR, GZ) sem extrair, com botão para extrair tudo.
/// [extractTo]: pasta de destino (padrão: ao lado do ZIP; arquivos vindos de outros apps vão para Downloads).
class ZipViewer extends StatefulWidget {
  const ZipViewer({super.key, required this.path, this.extractTo});
  final String path;
  final String? extractTo;

  @override
  State<ZipViewer> createState() => _ZipViewerState();
}

class _ZipViewerState extends State<ZipViewer> {
  late Future<List<ZipEntryInfo>> _entries = listZipJob(widget.path).result;

  Future<void> _unlock() async {
    final password = await promptText(context, 'Arquivo protegido', label: 'Senha', ok: 'Abrir', obscure: true);
    if (password != null) setState(() => _entries = listZipJob(widget.path, password: password).result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(baseName(widget.path), style: const TextStyle(fontSize: 18))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await extractFlow(context, widget.path, destDir: widget.extractTo);
          if (context.mounted) Navigator.pop(context);
        },
        icon: const Icon(Icons.unarchive_rounded),
        label: const Text('Extrair tudo'),
      ),
      body: FutureBuilder<List<ZipEntryInfo>>(
        future: _entries,
        builder: (context, snap) {
          if (snap.hasError) {
            final locked = isPasswordError(snap.error!);
            return EmptyState(
              icon: locked ? Icons.lock_rounded : Icons.folder_zip_rounded,
              title: locked ? 'Protegido por senha' : 'Arquivo inválido, corrompido ou formato não suportado',
              message: locked ? null : '${snap.error}',
              action: locked ? FilledButton.tonal(onPressed: _unlock, child: const Text('Digitar senha')) : null,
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
                  title: Text('${plural(files.length, 'arquivo', 'arquivos')} • ${formatBytes(total)} descompactado'),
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
