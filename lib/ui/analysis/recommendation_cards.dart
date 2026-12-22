import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/insights.dart';
import '../../l10n/l10n.dart';
import '../home/hub_tools.dart';
import '../trash_page.dart';
import '../widgets/common.dart';
import '../widgets/folder_icon.dart';
import 'cleaner_page.dart';
import 'items_page.dart';
import 'overview_cards.dart';
import '../widgets/line_icon.dart';

typedef _Spec = ({IconData icon, Color color, String title, String why});

_Spec _spec(Recommendation r, AppLocalizations l) => switch (r.kind) {
  RecKind.junk => (
    icon: Icons.cleaning_services_rounded,
    color: toolColor('clean'),
    title: l.analysisRecJunk,
    why: l.analysisRecJunkWhy,
  ),
  RecKind.duplicates => (
    icon: Icons.file_copy_rounded,
    color: toolColor('dupes'),
    title: l.analysisToolDuplicates,
    why: r.estimate != null ? l.analysisRecDuplicatesEstimateWhy : l.analysisRecDuplicatesWhy,
  ),
  RecKind.large => (
    icon: Icons.sd_card_alert_rounded,
    color: toolColor('large'),
    title: l.analysisToolLarge,
    why: l.analysisRecLargeWhy(formatBytes(largeFileBytes)),
  ),
  RecKind.videos => (
    icon: Icons.movie_rounded,
    color: FileKind.video.accent,
    title: l.analysisRecVideos,
    why: l.analysisRecVideosWhy(formatBytes(largeVideoBytes)),
  ),
  RecKind.oldDownloads => (
    icon: Icons.download_rounded,
    color: toolColor('downloader'),
    title: l.analysisRecOldDownloads,
    why: l.analysisRecOldDownloadsWhy(oldDownloadDays),
  ),
  RecKind.installedApks => (
    icon: Icons.android_rounded,
    color: toolColor('apps'),
    title: l.analysisRecInstalledApks,
    why: l.analysisRecInstalledApksWhy,
  ),
  RecKind.screenshots => (
    icon: Icons.screenshot_monitor_rounded,
    color: FileKind.image.accent,
    title: l.analysisRecScreenshots,
    why: l.analysisRecScreenshotsWhy,
  ),
  RecKind.messengers => (
    icon: Icons.forum_rounded,
    color: toolColor('send'),
    title: l.analysisRecMessengers,
    why: l.analysisRecMessengersWhy,
  ),
  RecKind.oldFiles => (
    icon: Icons.history_rounded,
    color: toolColor('recent'),
    title: l.analysisRecOldFiles,
    why: l.analysisRecOldFilesWhy(formatBytes(oldFileBytes)),
  ),
  RecKind.trash => (
    icon: Icons.delete_outline_rounded,
    color: toolColor('trash'),
    title: l.analysisRecTrash,
    why: l.analysisRecTrashWhy,
  ),
};

/// "O que dá para liberar" em uma lista só, maiores primeiro. Tocar abre a lista para revisar (nada é apagado sem a
/// pessoa escolher).
class RecommendationList extends StatelessWidget {
  const RecommendationList({super.key, required this.root, required this.recommendations});
  final String root;
  final List<Recommendation> recommendations;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, r) in recommendations.indexed) _RecRow(key: ValueKey(r.kind), root: root, rec: r, first: i == 0),
    ],
  );
}

class _RecRow extends StatelessWidget {
  const _RecRow({super.key, required this.root, required this.rec, required this.first});
  final String root;
  final Recommendation rec;
  final bool first; // a que mais libera sai em destaque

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
    // Mensageiros: primeiro as pastas ("WhatsApp Stickers" com 200 mil figurinhas não afoga as fotos).
    RecKind.messengers when rec.breakdown.isNotEmpty => _MessengerFoldersPage(
      root: root,
      title: s.title,
      shares: rec.breakdown,
      count: rec.count,
      all: () => rec.items.isNotEmpty
          ? ItemsPage.list(root, s.title, s.why, rec.items)
          : ItemsPage.insight(root, rec.kind, s.title, s.why),
    ),
    _ =>
      rec.items.isNotEmpty
          ? ItemsPage.list(root, s.title, s.why, rec.items)
          : ItemsPage.insight(root, rec.kind, s.title, s.why),
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = _spec(rec, l);
    final scheme = Theme.of(context).colorScheme;
    final size = formatBytes(rec.size);
    return LineRow(
      icon: IconBadge(s.icon, s.color, size: 40),
      title: s.title,
      subtitle: s.why,
      trailing: Text(
        rec.estimate != null ? l.analysisUpTo(size) : size,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: first ? scheme.primary : scheme.onSurface.withValues(alpha: .87),
        ),
      ),
      onTap: () => _push(context, _review(s)),
    );
  }
}

/// Uma subpasta do mensageiro (ex.: "WhatsApp Video"): toque revisa só ela.
Widget _shareRow(BuildContext context, String root, FolderShare share) => PreviewRow(
  item: AnalysisItem(path: share.path, size: share.size, isDir: true, label: share.label),
  leading: FolderIcon(path: share.path, size: 40),
  subtitle: [
    context.l10n.nFiles(share.count),
    if (share.sent > 0) context.l10n.analysisSent(formatBytes(share.sent)),
  ].join(' · '),
  onTap: () => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ItemsPage.under(
        root,
        share.path,
        share.label,
        share.sent > 0 ? context.l10n.analysisSentByYou(formatBytes(share.sent)) : context.l10n.analysisReceived,
      ),
    ),
  ),
);

/// "Ver tudo" dos mensageiros: cada subpasta com o seu tamanho; no fim, todos os arquivos juntos.
class _MessengerFoldersPage extends StatelessWidget {
  const _MessengerFoldersPage({
    required this.root,
    required this.title,
    required this.shares,
    required this.count,
    required this.all,
  });
  final String root;
  final String title;
  final List<FolderShare> shares;
  final int count;
  final Widget Function() all;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        for (final share in shares) _shareRow(context, root, share),
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const LineIcon(Icons.list_rounded),
          title: Text(context.l10n.analysisAllFiles),
          subtitle: Text(context.l10n.nFiles(count)),
          trailing: const LineIcon(Icons.chevron_right_rounded),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => all())),
        ),
      ],
    ),
  );
}
