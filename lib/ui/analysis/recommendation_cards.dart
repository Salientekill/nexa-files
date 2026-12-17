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
import '../widgets/common.dart';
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

/// "O que dá para liberar" em uma lista só, maiores primeiro, com a barra comparando uma com a outra. Tocar abre a
/// lista para revisar (nada é apagado sem a pessoa escolher); a seta mostra os maiores ali mesmo.
class RecommendationList extends StatelessWidget {
  const RecommendationList({super.key, required this.root, required this.recommendations});
  final String root;
  final List<Recommendation> recommendations;

  @override
  Widget build(BuildContext context) {
    final most = recommendations.fold(1, (m, r) => r.size > m ? r.size : m);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            for (final r in recommendations) _RecRow(key: ValueKey(r.kind), root: root, rec: r, share: r.size / most),
          ],
        ),
      ),
    );
  }
}

class _RecRow extends StatefulWidget {
  const _RecRow({super.key, required this.root, required this.rec, required this.share});
  final String root;
  final Recommendation rec;
  final double share; // do maior da lista

  @override
  State<_RecRow> createState() => _RecRowState();
}

class _RecRowState extends State<_RecRow> {
  bool _open = false;
  String get root => widget.root;
  Recommendation get rec => widget.rec;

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
    final what = rec.kind == RecKind.trash ? l.nItems(rec.count) : l.nFiles(rec.count);
    // Mensageiros: as subpastas ("WhatsApp Video"…) dizem mais que os arquivos soltos.
    final rows = rec.kind == RecKind.messengers
        ? [for (final share in rec.breakdown.take(3)) _shareRow(context, root, share)]
        : [
            for (final i in rec.preview)
              rec.kind == RecKind.trash ||
                      i
                          .isDir // lixeira e restos de apps: revisa na tela própria
                  ? itemPreview(context, root, i, _detail(i), onTap: () => _push(context, _review(s)))
                  : itemPreview(context, root, i, _detail(i)),
          ];
    final scheme = Theme.of(context).colorScheme;
    void review() => _push(context, _review(s));
    final size = formatBytes(rec.size);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: review,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
            child: Row(
              children: [
                IconBadge(s.icon, s.color),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            rec.estimate != null ? l.analysisUpTo(size) : size,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ExcludeSemantics(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: widget.share,
                            minHeight: 5,
                            color: s.color,
                            backgroundColor: scheme.surfaceContainerHighest,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(what, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: _open ? l.homeHide : l.homeShow,
                  icon: Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                  onPressed: () => setState(() => _open = !_open),
                ),
              ],
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.why, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
                ...rows,
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(onPressed: review, child: Text(s.action)),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _detail(AnalysisItem i) => rec.kind == RecKind.trash
      ? currentL10n.analysisDeletedAgo(formatRelativeDate(i.modified!))
      : AppState.instance.friendlyPath(parentOf(i.path));
}

/// Uma subpasta do mensageiro (ex.: "WhatsApp Video"): toque revisa só ela.
Widget _shareRow(BuildContext context, String root, FolderShare share) => PreviewRow(
  item: AnalysisItem(path: share.path, size: share.size, isDir: true, label: share.label),
  leading: FolderIcon(path: share.path, size: 40),
  subtitle: [
    context.l10n.nFiles(share.count),
    if (share.sent > 0) context.l10n.analysisSent(formatBytes(share.sent)),
  ].join(' • '),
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
          leading: const Icon(Icons.list_rounded),
          title: Text(context.l10n.analysisAllFiles),
          subtitle: Text(context.l10n.nFiles(count)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => all())),
        ),
      ],
    ),
  );
}
