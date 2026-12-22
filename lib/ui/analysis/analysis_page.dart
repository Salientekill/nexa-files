import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/insights_service.dart';
import '../../core/overview.dart';
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../home/hub_tools.dart';
import '../trash_page.dart';
import '../floating_nav_bar.dart';
import '../widgets/common.dart';
import '../widgets/menu_button.dart';
import 'app_storage_card.dart';
import 'cleaner_page.dart';
import 'history_card.dart';
import 'index_status.dart';
import 'items_page.dart';
import 'overview_cards.dart';
import 'recommendation_cards.dart';
import 'storage_hero.dart';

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
      index
          .ensureLoaded(root)
          .then(
            (_) {},
            onError: (Object e) {
              log(e);
              // O card mostra "Ainda não analisado" e o botão de atualizar; aqui vai o motivo.
              if (mounted) showSnack(context, '${context.l10n.analysisFailedTitle}: $e');
            },
          );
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
          appBar: AppBar(
            toolbarHeight: 48,
            leadingWidth: 48,
            titleSpacing: 0,
            leading: widget.root == null ? const MenuButton() : null,
            title: Text(context.l10n.analysisTitle),
            actions: [
              IndexRefreshButton(path: root),
              PopupMenuButton<String>(
                tooltip: context.l10n.browserMoreOptions,
                onSelected: (p) => setState(() => _root = p),
                itemBuilder: (_) => [
                  for (final v in app.volumes)
                    CheckedPopupMenuItem(value: v.path, checked: v.path == root, child: Text(v.label)),
                  // Analisa a pasta aberta na aba Arquivos (evita um seletor de pastas extra).
                  CheckedPopupMenuItem(
                    value: BrowserController.instance.tab.path,
                    checked: vol == null,
                    child: Text(context.l10n.analysisCurrentFolder),
                  ),
                ],
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () =>
                insights.recheck(root).then((_) {}, onError: (Object e) => debugPrint('Falha ao atualizar: $e')),
            child: ListView(
              padding: EdgeInsets.fromLTRB(12, 8, 12, pageEnd(context, extra: app.tasks.isEmpty ? 24 : 110)),
              children: [
                StorageHero(
                  root: root,
                  volume: vol,
                  index: idx,
                  summary: summary,
                  freeable: insights.freeable,
                  ready: insights.ready,
                  onReview: _review,
                  onOpenKind: (k) => _push(ItemsPage.kind(root, k)),
                ),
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
                SectionHeader(context.l10n.analysisToolsHeader),
                _tools(root),
                if (idx != null && top != null) ...[const SizedBox(height: 14), AllFilesCard(root: root, top: top)],
                if (overview != null && overview.recent.count > 0) ...[
                  const SizedBox(height: 10),
                  RecentCard(root: root, recent: overview.recent),
                ],
                if (overview != null && overview.appFolders.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  AppFoldersCard(root: root, apps: overview.appFolders),
                ],
                if (Platform.isAndroid) ...[
                  SectionHeader(context.l10n.analysisAppStorageHeader),
                  const AppStorageCard(),
                ],
                if (vol != null) ...[SectionHeader(context.l10n.analysisHistoryHeader), HistoryCard(root: root)],
              ],
            ),
          ),
        );
      },
    );
  }

  // Estático: a closure vai para o isolate do índice (nada do State junto).
  static FolderChunk Function(StorageIndex) _top(String root, int whole) =>
      (i) => folderPage(i, root, whole: whole, limit: 3);

  Widget _tools(String root) {
    final l = context.l10n;
    final tools = [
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
    return GridView(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: iconColumns(context, MediaQuery.sizeOf(context).width > 600 ? 10 : 5),
        // Ícone 44, vãos de 5 e até duas linhas de nome.
        mainAxisExtent: 60 + MediaQuery.textScalerOf(context).scale(11) * 1.2 * 2,
      ),
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final (icon, color, title, hint, page) in tools)
          Tooltip(
            message: hint,
            child: ToolTile(
              HubTool(title, icon, title, color, ToolCategory.clean, (_) => _push(page())),
              labelLines: 2,
            ),
          ),
      ],
    );
  }
}
