import 'package:material_ui/material_ui.dart';

import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/insights.dart';
import '../home/hub_tools.dart';
import '../trash_page.dart';
import '../widgets/common.dart';
import 'cleaner_page.dart';
import 'items_page.dart';

typedef _Spec = ({IconData icon, Color color, String title, String why, String action});

_Spec _spec(Recommendation r) => switch (r.kind) {
  RecKind.junk => (
    icon: Icons.cleaning_services_rounded,
    color: toolColor('clean'),
    title: 'Lixo e cache',
    why: 'Miniaturas, temporários, logs e restos de apps desinstalados.',
    action: 'Limpar',
  ),
  RecKind.duplicates => (
    icon: Icons.file_copy_rounded,
    color: toolColor('dupes'),
    title: 'Duplicados',
    why: r.estimate != null
        ? 'Arquivos com o mesmo tamanho. Toque para conferir o conteúdo.'
        : 'Cópias idênticas; a mais antiga de cada grupo é mantida.',
    action: r.estimate != null ? 'Conferir' : 'Revisar',
  ),
  RecKind.large => (
    icon: Icons.sd_card_alert_rounded,
    color: toolColor('large'),
    title: 'Arquivos grandes',
    why: 'Arquivos com ${formatBytes(largeFileBytes)} ou mais.',
    action: 'Revisar',
  ),
  RecKind.videos => (
    icon: Icons.movie_rounded,
    color: FileKind.video.accent,
    title: 'Vídeos grandes',
    why: 'Vídeos com ${formatBytes(largeVideoBytes)} ou mais.',
    action: 'Revisar',
  ),
  RecKind.oldDownloads => (
    icon: Icons.download_rounded,
    color: toolColor('downloader'),
    title: 'Downloads antigos',
    why: 'Na pasta Download e sem alteração há mais de $oldDownloadDays dias.',
    action: 'Revisar',
  ),
  RecKind.installedApks => (
    icon: Icons.android_rounded,
    color: toolColor('apps'),
    title: 'APKs já instalados',
    why: 'O app já está no aparelho; o instalador não é mais necessário.',
    action: 'Revisar',
  ),
  RecKind.screenshots => (
    icon: Icons.screenshot_monitor_rounded,
    color: FileKind.image.accent,
    title: 'Capturas de tela',
    why: 'Prints e gravações de tela acumulados.',
    action: 'Revisar',
  ),
  RecKind.messengers => (
    icon: Icons.forum_rounded,
    color: toolColor('send'),
    title: 'Mídias do WhatsApp e Telegram',
    why: 'Fotos, vídeos, áudios e documentos recebidos e enviados.',
    action: 'Revisar',
  ),
  RecKind.oldFiles => (
    icon: Icons.history_rounded,
    color: toolColor('recent'),
    title: 'Arquivos antigos',
    why: 'Com mais de ${formatBytes(oldFileBytes)} e sem alteração há mais de um ano.',
    action: 'Revisar',
  ),
  RecKind.trash => (
    icon: Icons.delete_outline_rounded,
    color: toolColor('trash'),
    title: 'Lixeira do Nexa',
    why: 'Itens excluídos ainda ocupam espaço até a lixeira ser esvaziada.',
    action: 'Abrir',
  ),
};

/// Cards de "o que dá para liberar", maiores primeiro. Cada um abre uma lista para revisar: nada é
/// apagado sem a pessoa escolher.
class RecommendationList extends StatelessWidget {
  const RecommendationList({super.key, required this.root, required this.recommendations});
  final String root;
  final List<Recommendation> recommendations;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, r) in recommendations.indexed) ...[
        if (i > 0) const SizedBox(height: 10),
        _RecCard(root: root, rec: r),
      ],
    ],
  );
}

class _RecCard extends StatelessWidget {
  const _RecCard({required this.root, required this.rec});
  final String root;
  final Recommendation rec;

  void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Widget _review(_Spec s) => switch (rec.kind) {
    RecKind.junk => CleanerPage(root: root),
    RecKind.duplicates => ItemsPage.duplicates(root),
    RecKind.large => ItemsPage.large(root),
    RecKind.trash => const TrashPage(),
    RecKind.screenshots => ItemsPage.list(root, s.title, s.why, rec.items, kind: FileKind.image),
    _ => ItemsPage.list(root, s.title, s.why, rec.items),
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = _spec(rec);
    final amount = '${rec.estimate != null ? 'até ' : ''}${formatBytes(rec.size)}';
    final what = rec.kind == RecKind.trash
        ? plural(rec.count, 'item', 'itens')
        : plural(rec.count, 'arquivo', 'arquivos');
    return Card(
      child: InkWell(
        onTap: () => _push(context, _review(s)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconBadge(s.icon, s.color),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        Text('$amount • $what', style: const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(s.why, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
              for (final share in rec.breakdown.take(6)) _shareRow(context, share),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(onPressed: () => _push(context, _review(s)), child: Text(s.action)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Uma subpasta do mensageiro (ex.: "WhatsApp Video"): toque revisa só ela.
  Widget _shareRow(BuildContext context, FolderShare share) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _push(
        context,
        ItemsPage.list(
          root,
          share.label,
          share.sent > 0 ? '${formatBytes(share.sent)} enviados por você' : 'Recebidos',
          [
            for (final i in rec.items)
              if (isWithin(share.path, i.path)) i,
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(54, 8, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(share.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    [
                      plural(share.count, 'arquivo', 'arquivos'),
                      if (share.sent > 0) '${formatBytes(share.sent)} enviados',
                    ].join(' • '),
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Text(formatBytes(share.size), style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
