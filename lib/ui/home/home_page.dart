import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/insights_service.dart';
import '../../core/format.dart';
import '../../core/storage_index_service.dart';
import '../../core/fs.dart';
import '../../core/platform_bridge.dart';
import '../analysis/items_page.dart';
import '../apps/apps_page.dart';
import '../browser/entry_actions.dart';
import '../settings_page.dart';
import '../shell.dart';
import '../update_prompt.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'hub_tools.dart';
import '../floating_nav_bar.dart';
import '../../l10n/l10n.dart';

/// Hub inicial no estilo do ES File Explorer: biblioteca, armazenamento, ferramentas, recentes e favoritos.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final root = primaryRoot();
        final tools = homeTools();
        final l10n = context.l10n;
        final external = app.volumes.skip(1).where((v) => v.removable).firstOrNull;
        final analyze = _AnalyzeCard(volume: app.volumes.firstOrNull, onTap: () => Nav.instance.value = Nav.analysis);
        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 48,
            leadingWidth: 48,
            // O menu lateral pertence ao Scaffold da shell, para cobrir também a barra de abas.
            leading: IconButton(
              tooltip: l10n.homeMenu,
              icon: const LineIcon(Icons.menu_rounded, size: 22),
              onPressed: () => Shell.scaffoldKey.currentState?.openDrawer(),
            ),
            titleSpacing: 0,
            title: const Text('Nexa Files'),
            actions: [
              IconButton(
                tooltip: l10n.homeSearchAll,
                icon: const LineIcon(Icons.search_rounded, size: 22),
                onPressed: () async {
                  final q = await promptText(
                    context,
                    l10n.homeSearchFiles,
                    label: l10n.homeNameContains,
                    ok: l10n.homeSearch,
                  );
                  if (q != null && q.isNotEmpty && context.mounted) _push(context, ItemsPage.search(root, q));
                },
              ),
              PopupMenuButton<String>(
                onSelected: (v) => switch (v) {
                  'settings' => _push(context, const SettingsPage()),
                  'update' => checkForUpdates(context, manual: true),
                  _ => _push(context, const AllToolsPage()),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'tools', child: Text(l10n.homeAllTools)),
                  PopupMenuItem(value: 'update', child: Text(l10n.homeCheckUpdate)),
                  PopupMenuItem(value: 'settings', child: Text(l10n.settings)),
                ],
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              RecentTimeline.invalidate();
              await app.refreshVolumes();
            },
            child: ListView(
              padding: EdgeInsets.fromLTRB(12, 8, 12, pageEnd(context, extra: app.tasks.isEmpty ? 24 : 110)),
              children: [
                _Library(
                  onOpen: (k) => k == null ? _push(context, const AppsPage()) : _push(context, ItemsPage.kind(root, k)),
                ),
                const SizedBox(height: 14),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Um pouco mais largo ao lado da análise: "Armazenamento" não cabe na metade em tela estreita.
                      Expanded(
                        flex: external == null ? 9 : 8,
                        child: _StorageCard(volume: app.volumes.firstOrNull, onTap: () => Nav.instance.openPlace(root)),
                      ),
                      const SizedBox(width: 8),
                      // Com cartão SD ou pendrive, ele fica ao lado do interno e a análise desce.
                      Expanded(
                        flex: 8,
                        child: external == null
                            ? analyze
                            : _StorageCard(volume: external, onTap: () => Nav.instance.openPlace(external.path)),
                      ),
                    ],
                  ),
                ),
                if (external != null) ...[const SizedBox(height: 8), analyze],
                for (final v in app.volumes.skip(1).where((v) => v != external)) ...[
                  const SizedBox(height: 8),
                  _StorageCard(volume: v, onTap: () => Nav.instance.openPlace(v.path)),
                ],
                const SizedBox(height: 9),
                GridView(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: MediaQuery.sizeOf(context).width > 600 ? 10 : 5,
                    // Ícone 44, vãos de 5 e uma linha de nome, que cresce com a letra do sistema.
                    mainAxisExtent: 60 + MediaQuery.textScalerOf(context).scale(11) * 1.3,
                  ),
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final t in tools) ToolTile(t),
                    ToolTile(
                      HubTool(
                        'all',
                        Icons.widgets_rounded,
                        l10n.homeAll,
                        const Color(0xFF64748B),
                        ToolCategory.system,
                        (c) => _push(c, const AllToolsPage()),
                      ),
                    ),
                  ],
                ),
                const RecentTimeline(),
                const SizedBox(height: 8),
                const _Favorites(),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Atalhos da biblioteca em quadrados coloridos (null = Apps).
class _Library extends StatelessWidget {
  const _Library({required this.onOpen});
  final void Function(FileKind?) onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = <(FileKind?, String, IconData, Color)>[
      (FileKind.image, l10n.homeLibPhotos, Icons.photo_rounded, FileKind.image.accent),
      (FileKind.video, l10n.homeLibVideos, Icons.videocam_rounded, FileKind.video.accent),
      (FileKind.document, l10n.homeLibDocuments, Icons.description_rounded, FileKind.document.accent),
      (FileKind.audio, l10n.homeLibMusic, Icons.music_note_rounded, FileKind.audio.accent),
      if (Platform.isAndroid)
        (null, 'Apps', Icons.android_rounded, FileKind.apk.accent)
      else
        (FileKind.apk, l10n.homeLibPrograms, Icons.apps_rounded, FileKind.apk.accent),
    ];
    return Row(
      children: [
        for (final (kind, label, icon, color) in items)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onOpen(kind),
              child: Column(
                children: [
                  IconBadge(icon, color, size: 52),
                  const SizedBox(height: 5),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _StorageCard extends StatelessWidget {
  const _StorageCard({required this.volume, required this.onTap});
  final StorageVolume? volume;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = volume;
    final f = v?.usedFraction ?? 0;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 88),
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              // Azul no dia a dia; vermelho só quando falta espaço de verdade.
              UsageRing(f, size: 48, stroke: 5, color: f >= .9 ? UsageBar.statusColor(f) : scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CardTitle(v?.label ?? context.l10n.homeStorage),
                    const SizedBox(height: 2),
                    Text(
                      v == null ? '—' : context.l10n.homeFree(formatBytes(v.free)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nome no cartão, em até 2 linhas. Uma palavra comprida ("Armazenamento") encolhe em vez de quebrar no meio.
class _CardTitle extends StatelessWidget {
  const _CardTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.2);
    final words = text.split(' ');
    if (words.length == 2 && words.any((w) => w.length > 10 && w.length < 20)) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(words.join('\n'), semanticsLabel: text, style: style),
      );
    }
    return Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: style);
  }
}

class _AnalyzeCard extends StatelessWidget {
  const _AnalyzeCard({required this.volume, required this.onTap});
  final StorageVolume? volume;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final index = StorageIndexService.instance, insights = InsightsService.instance;
    final visible = TickerMode.valuesOf(context).enabled;
    return ListenableBuilder(
      listenable: Listenable.merge([index, insights]),
      builder: (context, _) {
        final root = primaryRoot();
        final idx = index.indexFor(root);
        // Só a tela à vista pede o cálculo: a Análise usa o mesmo serviço, às vezes em outro volume.
        if (idx != null && visible) insights.update(root, idx);
        return _card(context, visible && idx != null && insights.ready ? insights.freeable : 0);
      },
    );
  }

  Widget _card(BuildContext context, int freeable) {
    final low = (volume?.usedFraction ?? 0) >= .9;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 88),
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              LineIcon(Icons.donut_large_rounded, size: 40, color: low ? UsageBar.statusColor(.95) : scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CardTitle(low ? context.l10n.homeLowSpace : context.l10n.homeAnalyzeSpace),
                    const SizedBox(height: 2),
                    Text(
                      freeable > 0
                          ? context.l10n.homeCanFree(formatBytes(freeable))
                          : low
                          ? context.l10n.homeLowSpaceHint
                          : context.l10n.homeAnalyzeSpaceHint,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: freeable > 0
                          ? TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: scheme.primary)
                          : TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Recentes": os 4 últimos arquivos dos últimos 3 dias, um por linha.
class RecentTimeline extends StatefulWidget {
  const RecentTimeline({super.key});

  static Future<List<AnalysisItem>>? _cache; // vem do índice de armazenamento; puxar para atualizar o atualiza
  static void invalidate() {
    final root = primaryRoot();
    _cache = StorageIndexService.instance.refresh(root).then((_) => _recent(root));
  }

  // Estático: a consulta vai para o isolate do índice e a closure não pode levar o BuildContext junto.
  static Future<List<AnalysisItem>> _recent(String root) => StorageIndexService.instance.query(
    root,
    // O índice pode ser de antes: o que já foi apagado ou movido não aparece.
    (i) => [
      for (final f in i.recent(root, 3).page(0, 500))
        if (File(f.path).existsSync()) f,
    ],
  );

  @override
  State<RecentTimeline> createState() => _RecentTimelineState();
}

class _RecentTimelineState extends State<RecentTimeline> {
  bool get _visible => !AppState.instance.homeHidden.contains('recent');
  bool? _onScreen;
  Object? _seen; // análise que gerou a lista atual

  @override
  void initState() {
    super.initState();
    StorageIndexService.instance.addListener(_indexChanged);
  }

  @override
  void dispose() {
    StorageIndexService.instance.removeListener(_indexChanged);
    super.dispose();
  }

  void _indexChanged() {
    final now = StorageIndexService.instance.indexFor(primaryRoot());
    if (now == null || identical(now, _seen)) return;
    _seen = now;
    _reload();
  }

  void _reload() {
    final next = RecentTimeline._recent(primaryRoot());
    setState(() {
      RecentTimeline._cache = next;
    });
  }

  /// Voltou para o Início: confere de novo, porque um arquivo da lista pode ter sido apagado em outra tela.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = TickerMode.valuesOf(context).enabled;
    if (now && _onScreen == false && StorageIndexService.instance.indexFor(primaryRoot()) != null) {
      RecentTimeline._cache = RecentTimeline._recent(primaryRoot());
    }
    _onScreen = now;
  }

  String _ago(DateTime d) {
    final m = DateTime.now().difference(d).inMinutes;
    if (m < 60) return context.l10n.homeMinutesAgo(m < 1 ? 1 : m);
    if (m < 60 * 24) return context.l10n.homeHoursAgo(m ~/ 60);
    return formatRelativeDate(d);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final root = primaryRoot();
    final future = RecentTimeline._cache ??= StorageIndexService.instance
        .ensureLoaded(root)
        .then((_) => RecentTimeline._recent(root));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          context.l10n.homeRecent,
          open: _visible,
          onToggle: () => setState(() => AppState.instance.toggleHomeSection('recent')),
          onSeeAll: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ItemsPage.recent(root))),
        ),
        if (_visible)
          FutureBuilder<List<AnalysisItem>>(
            future: future,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: LinearProgressIndicator());
              }
              if (snap.data!.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(context.l10n.homeNothingRecent, style: TextStyle(color: scheme.onSurfaceVariant)),
                );
              }
              final entries = [
                for (final i in snap.data!) FsEntry(path: i.path, isDir: false, size: i.size, modified: i.modified!),
              ];
              return Column(children: [for (final e in entries.take(4)) _row(context, e, entries)]);
            },
          ),
      ],
    );
  }

  Widget _row(BuildContext context, FsEntry e, List<FsEntry> all) {
    final dir = parentOf(e.path);
    return _HomeRow(
      icon: FileIcon(path: e.path, isDir: false, size: 40),
      title: e.name,
      subtitle: [AppState.instance.displayName(dir), formatBytes(e.size), _ago(e.modified)].join(' · '),
      onTap: () => openEntry(context, e, siblings: all),
      trailing: IconButton(
        tooltip: context.l10n.openFolder,
        icon: LineIcon(Icons.folder_rounded, size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
        onPressed: () => Nav.instance.openFolder(dir),
      ),
    );
  }
}

/// Linha de Recentes e Favoritos: ícone 40, nome, detalhe e um botão.
class _HomeRow extends StatelessWidget {
  const _HomeRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.trailing,
  });
  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    ),
  );
}

/// Título de uma seção do Início; tocar nele recolhe ou mostra.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {required this.open, required this.onToggle, this.onSeeAll});
  final String title;
  final bool open;
  final VoidCallback onToggle;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onToggle,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(
                children: [
                  Flexible(
                    child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (onSeeAll != null && open)
        TextButton(
          onPressed: onSeeAll,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 40),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.only(left: 12),
            textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          child: Text(context.l10n.homeSeeAll),
        ),
    ],
  );
}

class _Favorites extends StatefulWidget {
  const _Favorites();

  @override
  State<_Favorites> createState() => _FavoritesState();
}

class _FavoritesState extends State<_Favorites> {
  bool get _visible => !AppState.instance.homeHidden.contains('bookmarks');

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          context.l10n.homeBookmarks,
          open: _visible,
          onToggle: () => setState(() => AppState.instance.toggleHomeSection('bookmarks')),
        ),
        if (_visible && app.bookmarks.isEmpty)
          Text(context.l10n.homeBookmarksEmpty, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
        if (_visible)
          for (final b in app.bookmarks)
            _HomeRow(
              // Favorito pode ser arquivo: sem extensão conhecida, mostra como pasta.
              icon: PathIcon(path: b, size: 40, missingIsDir: true),
              title: app.displayName(b),
              subtitle: app.friendlyPath(b),
              onTap: () => openBookmark(context, b),
              trailing: IconButton(
                tooltip: context.l10n.browserRemoveBookmark,
                icon: const Icon(Icons.star_rounded, size: 20),
                color: scheme.primary,
                onPressed: () => app.toggleBookmark(b),
              ),
            ),
      ],
    );
  }
}
