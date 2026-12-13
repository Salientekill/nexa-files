import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/insights_service.dart';
import '../../core/overview.dart';
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../home/hub_tools.dart';
import '../trash_page.dart';
import '../widgets/common.dart';
import 'app_storage_card.dart';
import 'cleaner_page.dart';
import 'history_card.dart';
import 'items_page.dart';
import 'overview_cards.dart';
import 'recommendation_cards.dart';
import 'storage_hero.dart';
import 'treemap_page.dart';

/// Aba Análise: o centro do app. Uso do volume, o que dá para liberar, histórico e ferramentas,
/// tudo lido do índice de armazenamento.
class AnalysisPage extends StatefulWidget {
  const AnalysisPage({super.key, this.root});

  /// Aberta como tela própria (o "%" ao lado do caminho) já neste volume; null = a aba.
  final String? root;

  @override
  State<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends State<AnalysisPage> {
  late String? _root = widget.root;
  String? _requested; // raiz cujo índice salvo já foi pedido
  String? _scanned; // raiz cuja varredura já foi pedida (só com a aba visível)
  final _recsKey = GlobalKey();

  String _currentRoot(AppState app) => _root ?? (app.volumes.isNotEmpty ? app.volumes.first.path : app.home);

  /// Analisa a pasta aberta na aba Arquivos (evita um seletor de pastas extra).
  void _pickFolder() => setState(() => _root = BrowserController.instance.tab.path);

  void _push(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  void _review() {
    final target = _recsKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  /// Índice salvo sempre; a varredura só quando a aba está à vista (as abas são montadas juntas).
  void _ensureIndex(String root, bool visible) {
    final index = StorageIndexService.instance;
    void log(Object e) => debugPrint('Falha ao carregar a análise: $e');
    if (_requested != root) {
      _requested = root;
      index.preload(root).then((_) {}, onError: log);
    }
    if (visible && _scanned != root && index.indexFor(root) == null && !index.isBusy(root)) {
      _scanned = root;
      index.ensureLoaded(root).then((_) {}, onError: log);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final index = StorageIndexService.instance;
    final insights = InsightsService.instance;
    final visible = TickerMode.valuesOf(context).enabled;
    return ListenableBuilder(
      listenable: Listenable.merge([app, index, insights]),
      builder: (context, _) {
        final root = _currentRoot(app);
        final vol = app.volumes.where((v) => v.path == root).firstOrNull;
        _ensureIndex(root, visible);
        final idx = index.indexFor(root);
        // Recalcula só quando o índice muda. Só a tela à vista pede: a aba e uma tela aberta por cima podem estar em
        // volumes diferentes e ficariam disputando o cálculo.
        if (idx != null && visible) insights.update(root, idx);
        final summary = index.summaryOf(root);
        final whole = vol != null && vol.total > 0 ? vol.total : summary?.size ?? 0;
        final top = index.watch('top3:$root:$whole', root, _top(root, whole));
        final recs = idx != null ? insights.recommendations : const <Never>[];
        final overview = idx != null ? insights.insights : null;
        return Scaffold(
          appBar: AppBar(title: Text(context.l10n.analysisTitle)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
            children: [
              StorageHero(
                volumes: app.volumes,
                root: root,
                volume: vol,
                index: idx,
                summary: summary,
                freeable: insights.freeable,
                ready: insights.ready,
                onSelect: (p) => setState(() => _root = p),
                onPickFolder: _pickFolder,
                onReview: _review,
                onOpenKind: (k) => _push(ItemsPage.kind(root, k)),
              ),
              if (idx != null && top != null) ...[const SizedBox(height: 12), AllFilesCard(root: root, top: top)],
              if (overview != null && overview.recent.count > 0) ...[
                const SizedBox(height: 10),
                RecentCard(root: root, recent: overview.recent),
              ],
              if (recs.isNotEmpty) ...[
                SectionHeader(
                  context.l10n.analysisFreeableHeader,
                  key: _recsKey,
                  trailing: insights.computing
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : null,
                ),
                RecommendationList(root: root, recommendations: recs),
              ],
              if (overview != null && overview.appFolders.isNotEmpty) ...[
                const SizedBox(height: 10),
                AppFoldersCard(root: root, apps: overview.appFolders),
              ],
              if (Platform.isAndroid) ...[SectionHeader(context.l10n.analysisAppStorageHeader), const AppStorageCard()],
              if (vol != null) ...[SectionHeader(context.l10n.analysisHistoryHeader), HistoryCard(root: root)],
              SectionHeader(context.l10n.analysisToolsHeader),
              _tools(root),
              SectionHeader(context.l10n.analysisByKindHeader),
              _KindList(kinds: summary?.kinds ?? const {}, onOpen: (k) => _push(ItemsPage.kind(root, k))),
            ],
          ),
        );
      },
    );
  }

  // Estático: a closure vai para o isolate do índice (nada do State junto).
  static FolderChunk Function(StorageIndex) _top(String root, int whole) =>
      (i) => folderPage(i, root, whole: whole, limit: 3);

  Widget _tools(String root) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final tools = [
      (
        Icons.dashboard_rounded,
        toolColor('map'),
        l.analysisToolMap,
        l.analysisToolMapHint,
        () => TreemapPage(root: root),
      ),
      (
        Icons.cleaning_services_rounded,
        toolColor('clean'),
        l.analysisToolCleaner,
        l.analysisToolCleanerHint,
        () => CleanerPage(root: root),
      ),
      (
        Icons.file_copy_rounded,
        toolColor('dupes'),
        l.analysisToolDuplicates,
        l.analysisToolDuplicatesHint,
        () => ItemsPage.duplicates(root),
      ),
      (
        Icons.burst_mode_rounded,
        toolColor('dupes'),
        l.analysisToolSimilar,
        l.analysisToolSimilarHint,
        () => ItemsPage.similar(root),
      ),
      (
        Icons.sd_card_alert_rounded,
        toolColor('large'),
        l.analysisToolLarge,
        l.analysisToolLargeHint,
        () => ItemsPage.large(root),
      ),
      if (Platform.isAndroid)
        (
          Icons.android_rounded,
          toolColor('apps'),
          l.analysisRecInstalledApks,
          l.analysisRecInstalledApksWhy,
          () => ItemsPage.installedApks(root),
        ),
      (
        Icons.layers_clear_rounded,
        const Color(0xFF7A8699),
        l.analysisRedundantFiles,
        l.analysisRedundantHint,
        () => ItemsPage.redundant(root),
      ),
      (
        Icons.delete_sweep_rounded,
        toolColor('trash'),
        l.analysisToolTrash,
        l.analysisToolTrashHint,
        () => const TrashPage(),
      ),
    ];
    return Card(
      child: Column(
        children: [
          for (final (icon, color, title, subtitle, page) in tools)
            ListTile(
              leading: IconBadge(icon, color),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(subtitle, style: TextStyle(color: scheme.onSurfaceVariant)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _push(page()),
            ),
        ],
      ),
    );
  }
}

/// Cada tipo com o tamanho e uma barra fina proporcional ao maior.
class _KindList extends StatelessWidget {
  const _KindList({required this.kinds, required this.onOpen});
  final Map<FileKind, int> kinds;
  final void Function(FileKind) onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final b = Theme.of(context).brightness;
    final shown = FileKind.values.where((k) => k != FileKind.other).toList();
    final biggest = shown.fold(0, (m, k) => (kinds[k] ?? 0) > m ? kinds[k]! : m);
    return Card(
      child: Column(
        children: [
          for (final k in shown)
            ListTile(
              leading: IconBadge(k.icon, k.accent, size: 36),
              title: Text(k.label),
              subtitle: biggest > 0
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: (kinds[k] ?? 0) / biggest,
                          minHeight: 4,
                          color: k.color(b),
                          backgroundColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                    )
                  : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (kinds[k] != null) Text(formatBytes(kinds[k]!), style: TextStyle(color: scheme.onSurfaceVariant)),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              onTap: () => onOpen(k),
            ),
        ],
      ),
    );
  }
}
