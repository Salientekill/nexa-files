import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/insights.dart';
import '../../l10n/l10n.dart';
import '../home/hub_tools.dart';
import '../trash_page.dart';
import '../widgets/folder_icon.dart';
import 'cleaner_page.dart';
import 'items_page.dart';
import 'overview_cards.dart';

typedef _Spec = ({IconData icon, Color color, String title, String why, String action});

_Spec _spec(Recommendation r, AppLocalizations l) => switch (r.kind) {
  RecKind.junk => (
    icon: Icons.cleaning_services_rounded,
    color: toolColor('clean'),
    title: l.analysisRecJunk,
    why: l.analysisRecJunkWhy,
    action: l.clear,
  ),
  RecKind.duplicates => (
    icon: Icons.file_copy_rounded,
    color: toolColor('dupes'),
    title: l.analysisToolDuplicates,
    why: r.estimate != null ? l.analysisRecDuplicatesEstimateWhy : l.analysisRecDuplicatesWhy,
    action: r.estimate != null ? l.analysisCheck : l.analysisSeeAll,
  ),
  RecKind.large => (
    icon: Icons.sd_card_alert_rounded,
    color: toolColor('large'),
    title: l.analysisToolLarge,
    why: l.analysisRecLargeWhy(formatBytes(largeFileBytes)),
    action: l.analysisSeeAll,
  ),
  RecKind.videos => (
    icon: Icons.movie_rounded,
    color: FileKind.video.accent,
    title: l.analysisRecVideos,
    why: l.analysisRecVideosWhy(formatBytes(largeVideoBytes)),
    action: l.analysisSeeAll,
  ),
  RecKind.oldDownloads => (
    icon: Icons.download_rounded,
    color: toolColor('downloader'),
    title: l.analysisRecOldDownloads,
    why: l.analysisRecOldDownloadsWhy(oldDownloadDays),
    action: l.analysisSeeAll,
  ),
  RecKind.installedApks => (
    icon: Icons.android_rounded,
    color: toolColor('apps'),
    title: l.analysisRecInstalledApks,
    why: l.analysisRecInstalledApksWhy,
    action: l.analysisSeeAll,
  ),
  RecKind.screenshots => (
    icon: Icons.screenshot_monitor_rounded,
    color: FileKind.image.accent,
    title: l.analysisRecScreenshots,
    why: l.analysisRecScreenshotsWhy,
    action: l.analysisSeeAll,
  ),
  RecKind.messengers => (
    icon: Icons.forum_rounded,
    color: toolColor('send'),
    title: l.analysisRecMessengers,
    why: l.analysisRecMessengersWhy,
    action: l.analysisSeeAll,
  ),
  RecKind.oldFiles => (
    icon: Icons.history_rounded,
    color: toolColor('recent'),
    title: l.analysisRecOldFiles,
    why: l.analysisRecOldFilesWhy(formatBytes(oldFileBytes)),
    action: l.analysisSeeAll,
  ),
  RecKind.trash => (
    icon: Icons.delete_outline_rounded,
    color: toolColor('trash'),
    title: l.analysisRecTrash,
    why: l.analysisRecTrashWhy,
    action: l.open,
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
    final l = context.l10n;
    final s = _spec(rec, l);
    final what = rec.kind == RecKind.trash ? l.nItems(rec.count) : l.nFiles(rec.count);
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
      amount: rec.estimate != null ? l.analysisUpTo(formatBytes(rec.size)) : formatBytes(rec.size),
      why: '$what • ${s.why}',
      rows: rows,
      action: s.action,
      onOpen: () => _push(context, _review(s)),
    );
  }

  String _detail(AnalysisItem i) => rec.kind == RecKind.trash
      ? currentL10n.analysisDeletedAgo(formatRelativeDate(i.modified!))
      : AppState.instance.friendlyPath(parentOf(i.path));

  /// Uma subpasta do mensageiro (ex.: "WhatsApp Video"): toque revisa só ela.
  Widget _shareRow(BuildContext context, FolderShare share) => PreviewRow(
    item: AnalysisItem(path: share.path, size: share.size, isDir: true, label: share.label),
    leading: FolderIcon(path: share.path, size: 40),
    subtitle: [
      context.l10n.nFiles(share.count),
      if (share.sent > 0) context.l10n.analysisSent(formatBytes(share.sent)),
    ].join(' • '),
    onTap: () => _push(
      context,
      ItemsPage.under(
        root,
        share.path,
        share.label,
        share.sent > 0 ? context.l10n.analysisSentByYou(formatBytes(share.sent)) : context.l10n.analysisReceived,
      ),
    ),
  );
}
