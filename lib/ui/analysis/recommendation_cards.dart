import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/insights.dart';
import '../home/hub_tools.dart';
import '../trash_page.dart';
import '../widgets/common.dart';
import '../widgets/folder_icon.dart';
import 'cleaner_page.dart';
import 'items_page.dart';
import 'overview_cards.dart';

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
    action: r.estimate != null ? 'Conferir' : 'Ver tudo',
  ),
  RecKind.large => (
    icon: Icons.sd_card_alert_rounded,
    color: toolColor('large'),
    title: 'Arquivos grandes',
    why: 'Arquivos com ${formatBytes(largeFileBytes)} ou mais.',
    action: 'Ver tudo',
  ),
  RecKind.videos => (
    icon: Icons.movie_rounded,
    color: FileKind.video.accent,
    title: 'Vídeos grandes',
    why: 'Vídeos com ${formatBytes(largeVideoBytes)} ou mais.',
    action: 'Ver tudo',
  ),
  RecKind.oldDownloads => (
    icon: Icons.download_rounded,
    color: toolColor('downloader'),
    title: 'Downloads antigos',
    why: 'Na pasta Download e sem alteração há mais de $oldDownloadDays dias.',
    action: 'Ver tudo',
  ),
  RecKind.installedApks => (
    icon: Icons.android_rounded,
    color: toolColor('apps'),
    title: 'APKs já instalados',
    why: 'O app já está no aparelho; o instalador não é mais necessário.',
    action: 'Ver tudo',
  ),
  RecKind.screenshots => (
    icon: Icons.screenshot_monitor_rounded,
    color: FileKind.image.accent,
    title: 'Capturas de tela',
    why: 'Prints e gravações de tela acumulados.',
    action: 'Ver tudo',
  ),
  RecKind.messengers => (
    icon: Icons.forum_rounded,
    color: toolColor('send'),
    title: 'Mídias do WhatsApp e Telegram',
    why: 'Fotos, vídeos, áudios e documentos recebidos e enviados.',
    action: 'Ver tudo',
  ),
  RecKind.oldFiles => (
    icon: Icons.history_rounded,
    color: toolColor('recent'),
    title: 'Arquivos antigos',
    why: 'Com mais de ${formatBytes(oldFileBytes)} e sem alteração há mais de um ano.',
    action: 'Ver tudo',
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
    // Listas pequenas montadas aqui (APKs instalados); as do índice vêm em páginas do isolate.
    RecKind.installedApks => ItemsPage.list(root, s.title, s.why, rec.items),
    RecKind.screenshots => ItemsPage.insight(root, rec.kind, s.title, s.why, kind: FileKind.image),
    _ =>
      rec.items.isNotEmpty
          ? ItemsPage.list(root, s.title, s.why, rec.items)
          : ItemsPage.insight(root, rec.kind, s.title, s.why),
  };

  @override
  Widget build(BuildContext context) {
    final s = _spec(rec);
    final what = rec.kind == RecKind.trash
        ? plural(rec.count, 'item', 'itens')
        : plural(rec.count, 'arquivo', 'arquivos');
    // Mensageiros: as subpastas ("WhatsApp Video"…) dizem mais que os arquivos soltos.
    final rows = rec.kind == RecKind.messengers
        ? [for (final share in rec.breakdown.take(3)) _shareRow(context, share)]
        : [
            for (final i in rec.preview)
              rec.kind == RecKind.trash ||
                      i
                          .isDir // lixeira e restos de apps: revisa na tela própria
                  ? itemPreview(context, root, i, _detail(i), onTap: () => _push(context, _review(s)))
                  : itemPreview(context, root, i, _detail(i)),
          ];
    return PreviewCard(
      icon: s.icon,
      color: s.color,
      title: s.title,
      amount: '${rec.estimate != null ? 'até ' : ''}${formatBytes(rec.size)}',
      why: '$what • ${s.why}',
      rows: rows,
      action: s.action,
      onOpen: () => _push(context, _review(s)),
    );
  }

  String _detail(AnalysisItem i) => rec.kind == RecKind.trash
      ? 'Excluído ${formatRelativeDate(i.modified!)}'
      : AppState.instance.friendlyPath(parentOf(i.path));

  /// Uma subpasta do mensageiro (ex.: "WhatsApp Video"): toque revisa só ela.
  Widget _shareRow(BuildContext context, FolderShare share) => PreviewRow(
    item: AnalysisItem(path: share.path, size: share.size, isDir: true, label: share.label),
    leading: FolderIcon(path: share.path, size: 40),
    subtitle: [
      plural(share.count, 'arquivo', 'arquivos'),
      if (share.sent > 0) '${formatBytes(share.sent)} enviados',
    ].join(' • '),
    onTap: () => _push(
      context,
      ItemsPage.under(
        root,
        share.path,
        share.label,
        share.sent > 0 ? '${formatBytes(share.sent)} enviados por você' : 'Recebidos',
      ),
    ),
  );
}
