import 'package:material_ui/material_ui.dart';

import '../../core/apps.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../browser/details_sheet.dart';
import '../browser/entry_actions.dart';
import '../incoming_flows.dart';
import '../widgets/common.dart';
import 'zip_viewer.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// "Estação" de um APK aberto por outro app (como a "file transfer station" do ES): cartão com ícone,
/// nome, versão, pacote, versão instalada e tamanho; Instalar, Compartilhar, Copiar para… e Detalhes.
class ApkStationPage extends StatelessWidget {
  const ApkStationPage({super.key, required this.entry});
  final FsEntry entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.viewerApkTitle)),
      body: FutureBuilder<ApkInfo?>(
        future: apkInfo(entry.path),
        builder: (context, snap) {
          final info = snap.data;
          final loading = snap.connectionState != ConnectionState.done;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      FileIcon(path: entry.path, isDir: false, size: 72),
                      const SizedBox(height: 12),
                      Text(
                        info?.label.isNotEmpty == true ? info!.label : entry.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(entry.name, textAlign: TextAlign.center, style: muted),
                      const SizedBox(height: 16),
                      if (loading)
                        const LinearProgressIndicator()
                      else if (info == null)
                        Text(context.l10n.viewerApkUnreadable, style: muted)
                      else ...[
                        _row(context.l10n.viewerApkVersion, info.version.isEmpty ? '—' : info.version),
                        _row(context.l10n.viewerApkPackage, info.package),
                        _row(context.l10n.viewerApkInstalled, info.installed ?? context.l10n.viewerApkNotInstalled),
                      ],
                      _row(context.l10n.size, formatBytes(entry.size)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => installApk(entry.path).catchError((Object e) {
                  if (context.mounted) showSnack(context, context.l10n.viewerApkInstallerError(describeError(e)));
                }),
                icon: const LineIcon(Icons.install_mobile_rounded),
                label: Text(info?.installed != null ? context.l10n.viewerApkReinstall : context.l10n.viewerApkInstall),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => shareEntries([entry], context: context),
                      icon: const LineIcon(Icons.share_rounded),
                      label: Text(context.l10n.share),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => saveToFolderFlow(context, () => [entry.path], move: false),
                      icon: const LineIcon(Icons.file_copy_rounded),
                      label: Text(context.l10n.copyTo),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => showDetails(context, entry),
                icon: const LineIcon(Icons.info_outline_rounded),
                label: Text(context.l10n.details),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ZipViewer(path: entry.path))),
                icon: const LineIcon(Icons.folder_zip_outlined),
                label: Text(context.l10n.viewerApkViewContents),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}
