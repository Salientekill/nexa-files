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
import 'hub_tools.dart';
import '../../l10n/l10n.dart';

/// Hub inicial no estilo do ES File Explorer: biblioteca, armazenamento, ferramentas, recentes e favoritos.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final scheme = Theme.of(context).colorScheme;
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
            // O menu lateral pertence ao Scaffold da shell, para cobrir também a barra de abas.
            leading: IconButton(
              tooltip: l10n.homeMenu,
              icon: const Icon(Icons.menu_rounded),
              onPressed: () => Shell.scaffoldKey.currentState?.openDrawer(),
            ),
            titleSpacing: 0,
            title: const Text('Nexa Files'),
            actions: [
              IconButton(
                tooltip: l10n.homeSearchAll,
                icon: const Icon(Icons.search_rounded),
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
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 120),
              children: [
                _Library(
                  onOpen: (k) => k == null ? _push(context, const AppsPage()) : _push(context, ItemsPage.kind(root, k)),
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _StorageCard(volume: app.volumes.firstOrNull, onTap: () => Nav.instance.openPlace(root)),
                      ),
                      const SizedBox(width: 10),
                      // Com cartão SD ou pendrive, ele fica ao lado do interno e a análise desce.
                      Expanded(
                        child: external == null
                            ? analyze
                            : _StorageCard(volume: external, onTap: () => Nav.instance.openPlace(external.path)),
                      ),
                    ],
                  ),
                ),
                if (external != null) ...[const SizedBox(height: 10), analyze],
                for (final v in app.volumes.skip(1).where((v) => v != external)) ...[
                  const SizedBox(height: 10),
                  _StorageCard(volume: v, onTap: () => Nav.instance.openPlace(v.path)),
                ],
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: GridView(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: MediaQuery.sizeOf(context).width > 600 ? 10 : 5,
                        mainAxisExtent: 92,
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
                            scheme.outline,
                            ToolCategory.system,
                            (c) => _push(c, const AllToolsPage()),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const RecentTimeline(),
                const SizedBox(height: 12),
                const _Favorites(),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Atalhos da biblioteca em círculos coloridos (null = Apps).
class _Library extends StatelessWidget {
  const _Library({required this.onOpen});
  final void Function(FileKind?) onOpen;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final l10n = context.l10n;
    final items = <(FileKind?, String, IconData, Color)>[
      (FileKind.image, l10n.homeLibPhotos, Icons.photo_rounded, FileKind.image.accent),
      (FileKind.video, l10n.homeLibVideos, Icons.videocam_rounded, FileKind.video.accent),
      (FileKind.document, l10n.homeLibDocuments, Icons.description_rounded, FileKind.document.accent),
      (FileKind.audio, l10n.homeLibMusic, Icons.music_note_rounded, FileKind.audio.accent),
      if (Platform.isAndroid)
        (null, 'Apps', Icons.android_rounded, FileKind.audio.color(b))
      else
        (FileKind.apk, l10n.homeLibPrograms, Icons.apps_rounded, FileKind.audio.color(b)),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          for (final (kind, label, icon, color) in items)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onOpen(kind),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color.lerp(color, Colors.white, .25)!, color],
                          ),
                          boxShadow: [
                            BoxShadow(color: color.withValues(alpha: .35), blurRadius: 10, offset: const Offset(0, 4)),
                          ],
                        ),
                        child: Icon(icon, color: Colors.white, size: 28),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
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
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              UsageRing(f),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v?.label ?? context.l10n.homeStorage,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      v == null ? '—' : context.l10n.homeFree(formatBytes(v.free)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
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
    final low = (volume?.usedFraction ?? 0) >= .85;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.pie_chart_rounded, size: 44, color: low ? UsageBar.statusColor(.95) : scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      low ? context.l10n.homeLowSpace : context.l10n.homeAnalyzeSpace,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      freeable > 0
                          ? context.l10n.homeCanFree(formatBytes(freeable))
                          : low
                          ? context.l10n.homeLowSpaceHint
                          : context.l10n.homeAnalyzeSpaceHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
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

/// "Recentes" em linha do tempo: arquivos dos últimos 3 dias agrupados por pasta, com miniaturas.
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

  void _reload() => setState(() => RecentTimeline._cache = RecentTimeline._recent(primaryRoot()));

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
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 12),
        child: Column(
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
                    return const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator());
                  }
                  final groups = <String, List<AnalysisItem>>{};
                  for (final i in snap.data!) {
                    (groups[parentOf(i.path)] ??= []).add(i);
                  }
                  if (groups.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(context.l10n.homeNothingRecent, style: TextStyle(color: scheme.onSurfaceVariant)),
                    );
                  }
                  return Column(children: [for (final e in groups.entries.take(4)) _group(context, e.key, e.value)]);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _group(BuildContext context, String dir, List<AnalysisItem> items) {
    final scheme = Theme.of(context).colorScheme;
    final kinds = items.map((i) => FileKind.of(i.path)).toSet();
    final images = kinds.length == 1 && kinds.first == FileKind.image;
    final folder = AppState.instance.displayName(dir);
    final what = images
        ? context.l10n.homeRecentImagesIn(items.length, folder)
        : context.l10n.homeRecentFilesIn(items.length, folder);
    final entries = [for (final i in items) FsEntry(path: i.path, isDir: false, size: i.size, modified: i.modified!)];
    // Um arquivo só: uma linha basta.
    if (items.length == 1) {
      return ListTile(
        contentPadding: const EdgeInsets.only(right: 12),
        leading: FileIcon(path: entries.first.path, isDir: false, size: 48),
        title: Text(entries.first.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${_ago(items.first.modified!)} • $folder', maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: () => openEntry(context, entries.first, siblings: entries),
        trailing: IconButton(
          tooltip: context.l10n.openFolder,
          icon: const Icon(Icons.folder_open_rounded),
          onPressed: () => Nav.instance.openFolder(dir),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8, right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => Nav.instance.openFolder(dir),
            child: Row(
              children: [
                Text(
                  _ago(items.first.modified!),
                  style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    what,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: scheme.outline),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            // Foto se reconhece pela miniatura; o resto, pelo nome.
            height: images ? 72 : 76 + MediaQuery.textScalerOf(context).scale(16),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: entries.length.clamp(0, 8),
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) => Semantics(
                button: true,
                label: images ? entries[i].name : null,
                child: GestureDetector(
                  onTap: () => openEntry(context, entries[i], siblings: entries),
                  child: SizedBox(
                    width: 72,
                    child: Column(
                      children: [
                        FileIcon(path: entries[i].path, isDir: false, size: 72),
                        if (!images) ...[
                          const SizedBox(height: 4),
                          Text(
                            entries[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, height: 1.2),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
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
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Flexible(
                    child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (onSeeAll != null && open) TextButton(onPressed: onSeeAll, child: Text(context.l10n.homeSeeAll)),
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionTitle(
              context.l10n.homeBookmarks,
              open: _visible,
              onToggle: () => setState(() => AppState.instance.toggleHomeSection('bookmarks')),
            ),
            if (_visible && app.bookmarks.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8, right: 12),
                child: Text(context.l10n.homeBookmarksEmpty, style: TextStyle(color: scheme.onSurfaceVariant)),
              ),
            if (_visible)
              for (final b in app.bookmarks)
                ListTile(
                  contentPadding: const EdgeInsets.only(right: 4),
                  // Favorito pode ser arquivo: sem extensão conhecida, mostra como pasta.
                  leading: FileIcon(path: b, isDir: !FileSystemEntity.isFileSync(b), size: 40),
                  title: Text(app.displayName(b)),
                  subtitle: Text(app.friendlyPath(b), maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => openBookmark(context, b),
                  trailing: IconButton(
                    tooltip: context.l10n.browserRemoveBookmark,
                    icon: const Icon(Icons.star_rounded),
                    color: scheme.primary,
                    onPressed: () => app.toggleBookmark(b),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
