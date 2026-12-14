import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/content_hash.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/insights.dart';
import '../../core/insights_service.dart';
import '../../core/job_builders.dart';
import '../../core/jobs.dart';
import '../../core/search_filter.dart';

import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../../core/storage_report.dart' show reportFromIndex;
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart';
import '../browser/entry_more_actions.dart';
import '../shell.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import 'albums_page.dart';
import 'search_filter_bar.dart';
import 'stage_view.dart';

enum ItemsMode { search, kind, large, duplicates, similar, recent }

/// Itens por página vindos do isolate do índice ("carregar mais" automático ao rolar).
const _pageSize = 500;

/// Lado de cada item aberto no visualizador a partir da grade (a lista inteira pode ter 300 mil).
const _siblingWindow = 250;

/// Busca uma página (a partir de [offset]) com o filtro atual.
typedef ChunkFetch = Job<ItemsChunk> Function(int offset, OnProgress p, SearchFilter filter);

/// Lista calculada de uma vez (disco, hash, lista pronta) como uma única página.
Job<ItemsChunk> _whole(Job<List<AnalysisItem>> job) => Job.wrap(
  job.result.then((l) => (total: l.length, bytes: l.fold<int>(0, (s, i) => s + i.size), items: l)),
  onCancel: job.cancel,
);

// Montadores das listas do índice: funções de nível superior para que a closure que vai ao isolate
// só leve estes parâmetros.
Iterable<AnalysisItem> Function(StorageIndex) _searchList(String dir, String query, SearchFilter f) =>
    (i) => i.search(dir, query, filter: f);
Iterable<AnalysisItem> Function(StorageIndex) _kindList(String root, FileKind kind, bool skipNomedia) =>
    (i) => i.filesOfKind(root, kind, skipNomedia: skipNomedia);
Iterable<AnalysisItem> Function(StorageIndex) _recentList(String root, int days, SearchFilter f) =>
    (i) => filterRecent(i.recent(root, recentWindowDays(f, days)), f);
Iterable<AnalysisItem> Function(StorageIndex) _largeList(String root, int minBytes) =>
    (i) => i.largest(root, minBytes: minBytes, limit: 10000);
Iterable<AnalysisItem> Function(StorageIndex) _insightList(String root, RecKind kind) =>
    (i) => insightList(i, root, kind);
Iterable<AnalysisItem> Function(StorageIndex) _underList(String path) =>
    (i) => filesUnder(i, path);

List<AnalysisItem> Function(StorageIndex, QueryContext) _redundantList(String root) =>
    (i, _) => reportFromIndex(i, root).redundant;
List<AnalysisItem> Function(StorageIndex, QueryContext) _apkList(String root) =>
    (i, _) => apkFiles(i.nodeAt(root)!, root).page(0, 300);

String _filterKey(SearchFilter f) => '${f.kind?.name}:${f.minBytes}:${f.maxBytes}:${f.modified.name}';

// Nível superior: a closure vai para outro isolate.
Future<bool> _sameContent(String a, String b) => Isolate.run(() => sameBytes(a, b));

/// Executa uma varredura em segundo plano e mostra os resultados com seleção e exclusão. Listas do
/// índice chegam em páginas; as demais, inteiras.
class ItemsPage extends StatefulWidget {
  const ItemsPage._(
    this.mode,
    this.root,
    this.title,
    this.subtitle,
    this.fetch, {
    this.kind,
    this.filterable = false,
    this.live = false,
    this.minBytes = 0,
    this.stage,
  });

  /// Busca por nome com filtros (tipo, tamanho, data) numa fileira de chips acima dos resultados.
  /// Dentro de uma pasta já indexada consulta o índice; fora dele percorre o disco.
  factory ItemsPage.search(String dir, String query) => ItemsPage._(
    ItemsMode.search,
    dir,
    currentL10n.analysisSearchTitle(query),
    baseName(dir),
    (o, p, f) => StorageIndexService.instance.indexFor(dir) != null
        ? indexPageJob(dir, 'search:$dir:$query:${_filterKey(f)}', _searchList(dir, query, f), o, _pageSize, p)
        : _whole(searchJob(dir, query, p, filter: f)),
    filterable: true,
  );

  factory ItemsPage.kind(String root, FileKind kind) {
    // Como nas galerias: pastas com .nomedia (miniaturas, figurinhas, cache de apps) ficam de fora.
    // Lido aqui: a consulta roda no isolate do índice, onde o AppState não está carregado.
    final skipNomedia =
        AppState.instance.settings.respectNomedia &&
        const {FileKind.image, FileKind.video, FileKind.audio}.contains(kind);
    final key = 'kind:$root:${kind.name}:$skipNomedia';
    return ItemsPage._(
      ItemsMode.kind,
      root,
      kind.label,
      currentL10n.analysisNewestFirst,
      (o, p, _) => indexPageJob(root, key, _kindList(root, kind, skipNomedia), o, _pageSize, p),
      kind: kind,
      live: true,
    );
  }

  factory ItemsPage.content(String dir, String query) => ItemsPage._(
    ItemsMode.search,
    dir,
    currentL10n.analysisContentTitle(query),
    currentL10n.analysisTextFilesIn(baseName(dir)),
    (_, p, _) => _whole(contentSearchJob(dir, query, p)),
  );

  factory ItemsPage.recent(String root, {int days = 7}) => ItemsPage._(
    ItemsMode.recent,
    root,
    currentL10n.analysisRecent,
    currentL10n.analysisChangedInDays(days),
    (o, p, f) => indexPageJob(root, 'recent:$root:$days:${_filterKey(f)}', _recentList(root, days, f), o, _pageSize, p),
    filterable: true,
    live: true,
  );

  factory ItemsPage.large(String root, {int minBytes = 100 * 1024 * 1024}) => ItemsPage._(
    ItemsMode.large,
    root,
    currentL10n.analysisToolLarge,
    currentL10n.analysisSizeOrMore(formatBytes(minBytes)),
    (o, p, _) => indexPageJob(root, 'large:$root:$minBytes', _largeList(root, minBytes), o, _pageSize, p),
    live: true,
    minBytes: minBytes,
  );

  factory ItemsPage.duplicates(String root) {
    final stage = ValueNotifier<StageProgress?>(null);
    return ItemsPage._(
      ItemsMode.duplicates,
      root,
      currentL10n.analysisToolDuplicates,
      currentL10n.analysisIdenticalContent,
      (_, p, _) => _whole(indexDuplicatesJob(root, p, (s) => stage.value = s)),
      stage: stage,
    );
  }

  factory ItemsPage.similar(String root) {
    final stage = ValueNotifier<StageProgress?>(null);
    return ItemsPage._(
      ItemsMode.similar,
      root,
      currentL10n.analysisToolSimilar,
      currentL10n.analysisSimilarSubtitle,
      (_, p, _) => _whole(indexSimilarImagesJob(root, p, (s) => stage.value = s)),
      stage: stage,
    );
  }

  /// Lista já calculada (ex.: lixeira, APKs instalados), com seleção e exclusão. [kind] imagem = grade.
  factory ItemsPage.list(String root, String title, String subtitle, List<AnalysisItem> items, {FileKind? kind}) =>
      ItemsPage._(
        ItemsMode.recent,
        root,
        title,
        subtitle,
        (_, _, _) => _whole(Job.wrap(Future.value(items))),
        kind: kind,
      );

  /// Temporários, logs, arquivos e pastas vazios.
  factory ItemsPage.redundant(String root) => ItemsPage._(
    ItemsMode.recent,
    root,
    currentL10n.analysisRedundantFiles,
    currentL10n.analysisRedundantHint,
    (_, p, _) => _whole(Job.wrap(_redundant(root, p))),
  );

  static Future<List<AnalysisItem>> _redundant(String root, OnProgress p) =>
      StorageIndexService.instance.queryJob(root, _redundantList(root), onProgress: p).result;

  /// Arquivos .apk cujo app já está no aparelho.
  factory ItemsPage.installedApks(String root) => ItemsPage._(
    ItemsMode.recent,
    root,
    currentL10n.analysisRecInstalledApks,
    currentL10n.analysisRecInstalledApksWhy,
    (_, p, _) => _whole(Job.wrap(_findInstalledApks(root, p))),
  );

  static Future<List<AnalysisItem>> _findInstalledApks(String root, OnProgress p) async {
    final apks = await StorageIndexService.instance.queryJob(root, _apkList(root), onProgress: p).result;
    return InsightsService.installedApks(apks, onProgress: p);
  }

  /// Lista completa de um card da Análise, em páginas (fica no isolate do índice).
  factory ItemsPage.insight(String root, RecKind rec, String title, String subtitle, {FileKind? kind}) => ItemsPage._(
    ItemsMode.recent,
    root,
    title,
    subtitle,
    (o, p, _) => indexPageJob(root, 'rec:$root:${rec.name}', _insightList(root, rec), o, _pageSize, p),
    kind: kind,
    live: true,
  );

  /// Arquivos sob [path] (ex.: uma subpasta do WhatsApp), maiores primeiro.
  factory ItemsPage.under(String root, String path, String title, String subtitle) => ItemsPage._(
    ItemsMode.recent,
    root,
    title,
    subtitle,
    (o, p, _) => indexPageJob(path, 'under:$path', _underList(path), o, _pageSize, p),
    live: true,
  );

  final ItemsMode mode;
  final String root;
  final String title;
  final String subtitle;
  final FileKind? kind;
  final ChunkFetch fetch;

  /// Mostra os filtros (tipo, tamanho, data) acima dos resultados.
  final bool filterable;

  /// Resultado vem do índice: refaz a consulta quando ele é atualizado.
  final bool live;

  /// Tamanho mínimo da lista de arquivos grandes (para o resumo).
  final int minBytes;

  /// Etapa atual das análises demoradas (duplicados, semelhantes).
  final ValueNotifier<StageProgress?>? stage;

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  /// Último resultado das análises demoradas: quem sai da tela sem querer o encontra ao voltar, enquanto o índice
  /// for o mesmo.
  static final _kept = <ItemsMode, (String root, IndexInfo? index, ItemsChunk chunk)>{};

  Job<ItemsChunk>? _job, _moreJob;
  List<AnalysisItem>? _items; // páginas já carregadas
  int _total = 0, _bytes = 0; // da lista inteira
  String? _error;
  int _scanned = 0;
  final Set<String> _selected = {};

  bool get _gridMode => widget.kind == FileKind.image;
  Map<int, String> _keepers = const {};
  KeepRule _rule = KeepRule.oldest;
  String? _keepFolder;
  bool _cleaning = false; // removendo cópias: confere os bytes de cada uma

  bool get _grouped => widget.mode == ItemsMode.duplicates || widget.mode == ItemsMode.similar;

  Map<int, String> _keepersOf(List<AnalysisItem> items) => duplicateKeepers(items, rule: _rule, folder: _keepFolder);

  /// Smart select: troca qual cópia de cada grupo fica ("Numa pasta…" pede a pasta).
  Future<void> _setRule(KeepRule rule) async {
    var folder = _keepFolder;
    if (rule == KeepRule.inFolder) {
      folder = await pickFolder(context, title: context.l10n.analysisKeepCopiesInFolder, start: widget.root);
      if (folder == null || !mounted) return;
    }
    setState(() {
      _rule = rule;
      _keepFolder = folder;
      _keepers = _keepersOf(_items ?? const []);
      _selected.clear();
    });
  }

  /// Marca, em cada grupo de semelhantes, todas menos a escolhida por [rule]. Nada é apagado: a pessoa revisa.
  void _selectExcept(KeepRule rule) {
    final plan = planDuplicateRemoval(_items!, rule: rule);
    setState(() {
      _selected
        ..clear()
        ..addAll(plan.map((i) => i.path));
    });
  }

  SearchFilter _filter = const SearchFilter();

  final _index = StorageIndexService.instance;
  final _scroll = ScrollController();
  IndexInfo? _seen;

  @override
  void initState() {
    super.initState();
    if (widget.live) {
      _seen = _index.indexFor(widget.root);
      _index.addListener(_onIndex);
    }
    _run();
  }

  @override
  void dispose() {
    _index.removeListener(_onIndex);
    _job?.cancel();
    _moreJob?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// O índice foi atualizado (ex.: depois de excluir algo): refaz a consulta, salvo no meio de uma seleção.
  void _onIndex() {
    final idx = _index.indexFor(widget.root);
    if (idx == null || identical(idx, _seen)) return;
    final first = _seen == null;
    _seen = idx;
    if (!first && _items != null && _selected.isEmpty) _run();
  }

  /// Filtros mudaram: refaz a varredura (o limite de resultados vale depois do filtro, não antes).
  void _setFilter(SearchFilter f) {
    _job?.cancel();
    setState(() {
      _filter = f;
      _items = null;
      _error = null;
      _scanned = 0;
      _selected.clear();
    });
    _run();
  }

  Future<void> _run() async {
    void progress(int n) {
      if (mounted) setState(() => _scanned = n);
    }

    _job?.cancel();
    _moreJob?.cancel();
    _moreJob = null;
    final kept = _kept[widget.mode];
    final reuse = kept != null && kept.$1 == widget.root && identical(kept.$2, _index.indexFor(widget.root));
    final job = _job = reuse ? Job.wrap(Future.value(kept.$3)) : widget.fetch(0, progress, _filter);
    try {
      final chunk = await job.result;
      if (_grouped) _kept[widget.mode] = (widget.root, _index.indexFor(widget.root), chunk);
      if (mounted) {
        setState(() {
          _items = chunk.items;
          _total = chunk.total;
          _bytes = chunk.bytes;
          if (widget.mode == ItemsMode.duplicates) _keepers = _keepersOf(chunk.items);
        });
        if (widget.mode == ItemsMode.duplicates) InsightsService.instance.confirmDuplicates(widget.root, chunk.items);
      }
    } on JobCancelled {
      // Saiu da tela: nada a fazer.
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// Próxima página, quando a rolagem chega perto do fim do que já veio.
  Future<void> _more() async {
    final have = _items;
    if (have == null || _moreJob != null || have.length >= _total) return;
    final job = _moreJob = widget.fetch(have.length, (_) {}, _filter);
    try {
      final chunk = await job.result;
      if (mounted && identical(_moreJob, job) && identical(_items, have)) {
        setState(() => _items = [...have, ...chunk.items]);
      }
    } on JobCancelled {
      // Lista refeita ou tela fechada.
    } catch (e) {
      if (mounted) showSnack(context, context.l10n.analysisLoadMoreFailed('$e'));
    } finally {
      if (identical(_moreJob, job)) _moreJob = null;
    }
  }

  FsEntry _entry(AnalysisItem i) =>
      FsEntry(path: i.path, isDir: i.isDir, size: i.size, modified: i.modified ?? DateTime.now());

  void _open(AnalysisItem i) {
    if (_selected.isNotEmpty) return _toggle(i.path);
    if (i.isDir) {
      Navigator.pop(context);
      Nav.instance.openFolder(i.path);
      return;
    }
    // Só uma janela em volta do item vai para o visualizador (nada de uma lista de 300 mil por toque).
    final items = _items!;
    final at = items.indexOf(i);
    final siblings = _gridMode && at >= 0
        ? [
            for (final s in items.sublist(max(0, at - _siblingWindow), min(items.length, at + _siblingWindow + 1)))
              _entry(s),
          ]
        : const <FsEntry>[];
    openEntry(context, _entry(i), siblings: siblings);
  }

  void _toggle(String p) => setState(() => _selected.contains(p) ? _selected.remove(p) : _selected.add(p));

  /// Tira [gone] do que já foi carregado (e dos totais da lista inteira).
  void _drop(Set<String> gone) {
    final removed = _items!.where((i) => gone.contains(i.path)).toList();
    _items = _items!.where((i) => !gone.contains(i.path)).toList();
    _total -= removed.length;
    _bytes -= removed.fold<int>(0, (s, i) => s + i.size);
  }

  Future<void> _delete(List<String> paths) async {
    if (await deleteFlow(context, paths)) {
      final gone = paths.toSet();
      setState(() {
        _drop(gone);
        if (_grouped) {
          _items = _dropLonelyGroups(_items!);
          _keepers = _keepersOf(_items!);
        }
        _selected.clear();
      });
    }
  }

  List<AnalysisItem> _dropLonelyGroups(List<AnalysisItem> items) {
    final count = <int, int>{};
    for (final i in items) {
      count[i.group] = (count[i.group] ?? 0) + 1;
    }
    return items.where((i) => count[i.group]! > 1).toList();
  }

  Future<void> _cleanDuplicates() async {
    final plan = planDuplicateRemoval(_items!, selected: _selected, rule: _rule, folder: _keepFolder);
    if (plan.isEmpty) {
      showSnack(context, context.l10n.analysisNothingToRemove);
      return;
    }
    final size = plan.fold<int>(0, (t, i) => t + i.size);
    final ok = await confirm(
      context,
      context.l10n.analysisTrashCopiesTitle(plan.length),
      context.l10n.analysisTrashCopiesMessage(formatBytes(size)),
      ok: context.l10n.analysisMove,
      cancel: context.l10n.cancel,
    );
    if (!ok) return;
    final keepers = _keepersOf(_items!);
    final moved = <String>[];
    var skipped = 0;
    setState(() => _cleaning = true);
    for (final victim in plan) {
      // A análise pode estar velha, e ela compara resumos do conteúdo: só remove se, agora, os dois arquivos têm
      // mesmo os mesmos bytes.
      final keeper = keepers[victim.group];
      if (keeper == null || !await _sameContent(keeper, victim.path)) {
        skipped++;
        continue;
      }
      try {
        await AppState.instance.trash.moveToTrash(victim.path); // sempre lixeira, mesmo com ela desligada
        moved.add(victim.path);
      } on FileSystemException {
        skipped++;
      }
    }
    StorageIndexService.instance.markDirty(moved);
    if (!mounted) return;
    final gone = moved.toSet();
    setState(() {
      _cleaning = false;
      _items = _dropLonelyGroups(_items!.where((i) => !gone.contains(i.path)).toList());
      _keepers = _keepersOf(_items!);
      _selected.clear();
    });
    final done = context.l10n.analysisCopiesTrashed(moved.length);
    showSnack(context, skipped > 0 ? '$done • ${context.l10n.analysisCopiesSkipped(skipped)}' : done);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final selecting = _selected.isNotEmpty;
    return PopScope(
      // "Voltar" com itens marcados só desmarca: sair perderia uma análise de minutos.
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_selected.clear);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                selecting ? context.l10n.nSelected(_selected.length) : widget.title,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              Text(
                widget.subtitle,
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          actions: [
            if (!selecting &&
                widget.mode == ItemsMode.kind &&
                (widget.kind == FileKind.image || widget.kind == FileKind.video))
              IconButton(
                tooltip: context.l10n.analysisAlbums,
                icon: const Icon(Icons.photo_album_rounded),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AlbumsPage(root: widget.root, kind: widget.kind!),
                  ),
                ),
              ),
            if (!selecting && widget.mode == ItemsMode.duplicates && items != null && items.isNotEmpty)
              PopupMenuButton<KeepRule>(
                tooltip: context.l10n.analysisWhichCopyToKeep,
                icon: const Icon(Icons.rule_rounded),
                onSelected: _setRule,
                itemBuilder: (_) => [
                  PopupMenuItem(enabled: false, child: Text(context.l10n.analysisKeepInEachGroup)),
                  for (final r in const [KeepRule.oldest, KeepRule.newest, KeepRule.shortestPath, KeepRule.inFolder])
                    CheckedPopupMenuItem(value: r, checked: r == _rule, child: Text(r.label)),
                ],
              ),
            if (widget.mode == ItemsMode.similar && items != null && items.isNotEmpty)
              PopupMenuButton<KeepRule>(
                tooltip: context.l10n.analysisSelectExcept,
                icon: const Icon(Icons.rule_rounded),
                onSelected: _selectExcept,
                itemBuilder: (_) => [
                  PopupMenuItem(enabled: false, child: Text(context.l10n.analysisSelectExcept)),
                  for (final r in const [KeepRule.largest, KeepRule.smallest, KeepRule.newest, KeepRule.oldest])
                    PopupMenuItem(value: r, child: Text(r.label)),
                ],
              ),
            if (items != null && items.isNotEmpty)
              IconButton(
                tooltip: _selected.length == items.length
                    ? context.l10n.analysisClearSelection
                    : context.l10n.analysisSelectAll,
                icon: Icon(_selected.length == items.length ? Icons.deselect_rounded : Icons.select_all_rounded),
                onPressed: () => setState(() {
                  final all = _selected.length == items.length;
                  _selected.clear();
                  if (!all) _selected.addAll(items.map((i) => i.path));
                }),
              ),
            if (selecting)
              IconButton(
                tooltip: context.l10n.share,
                icon: const Icon(Icons.share_rounded),
                onPressed: () => shareEntries(items!.where((i) => _selected.contains(i.path)).map(_entry).toList()),
              ),
          ],
        ),
        bottomNavigationBar: selecting ? _selectionBar() : null,
        floatingActionButton: widget.mode == ItemsMode.duplicates && items != null && items.isNotEmpty
            ? FloatingActionButton.extended(
                onPressed: _cleaning ? null : _cleanDuplicates,
                icon: _cleaning
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Icon(Icons.auto_delete_rounded),
                label: Text(
                  selecting ? context.l10n.analysisRemoveSelectedCopies : context.l10n.analysisRemoveExtraCopies,
                ),
              )
            : null,
        body: !widget.filterable
            ? _body(items)
            : Column(
                children: [
                  SearchFilterBar(filter: _filter, onChanged: _setFilter),
                  Expanded(child: _body(items)),
                ],
              ),
      ),
    );
  }

  /// Como no ES: Mover para / Excluir na base da tela enquanto há seleção.
  Widget _selectionBar() {
    final paths = _selected.toList();
    Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label),
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(56)),
      ),
    );
    return BottomAppBar(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          action(Icons.drive_file_move_rounded, context.l10n.analysisMoveTo, () async {
            await copyToFlow(context, paths, move: true);
            if (mounted) setState(_selected.clear); // o índice atualiza a lista quando a transferência terminar
          }),
          action(Icons.delete_outline_rounded, context.l10n.delete, () => _delete(paths)),
        ],
      ),
    );
  }

  Widget _body(List<AnalysisItem>? items) {
    if (_error != null) {
      return EmptyState(icon: Icons.error_outline_rounded, title: context.l10n.analysisFailedTitle, message: _error);
    }
    if (items == null) {
      final stage = widget.stage;
      if (stage == null) return _counting();
      return ValueListenableBuilder(
        valueListenable: stage,
        builder: (_, p, _) =>
            p == null ? _counting() : StageView(progress: p, similar: widget.mode == ItemsMode.similar),
      );
    }
    if (items.isEmpty) {
      return EmptyState(icon: Icons.check_circle_outline_rounded, title: context.l10n.analysisNothingFound);
    }
    return _results(items);
  }

  Widget _counting() => EmptyState(
    icon: Icons.manage_search_rounded,
    title: context.l10n.analysisAnalyzing,
    message: context.l10n.analysisNFilesChecked(_scanned),
    action: const SizedBox(width: 200, child: LinearProgressIndicator()),
  );

  Widget _results(List<AnalysisItem> items) {
    final header = _summary(items);
    if (_gridMode) {
      return _draggable(
        CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverToBoxAdapter(child: header),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 96),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 120,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  if (i >= items.length - 60) _more();
                  return _gridTile(items[i]);
                },
              ),
            ),
          ],
        ),
      );
    }
    // Alturas conhecidas: arrastar até o fim de uma lista de milhares não monta os itens do caminho.
    final scaler = MediaQuery.textScalerOf(context);
    final line = scaler.scale(14) * 1.5, title = scaler.scale(16) * 1.5;
    final row = max(72.0, 18 + title + line), withSnippet = max(88.0, 18 + title + 3 * line);
    double height(int i) => i == 0
        ? 20 + line
        : (items[i - 1].snippet == null ? row : withSnippet) + (_startsGroup(items, i - 1) ? 20 + line : 0);
    return _draggable(
      ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: items.length + 1,
        itemExtentBuilder: (i, _) => i <= items.length ? height(i) : null,
        itemBuilder: (_, i) {
          if (i >= items.length - 30) _more();
          return i == 0 ? header : _tile(items, i - 1);
        },
      ),
    );
  }

  Widget _draggable(Widget list) => ScrollConfiguration(
    behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false), // no PC já viria uma
    child: Scrollbar(controller: _scroll, interactive: true, thumbVisibility: true, child: list),
  );

  /// O item abre um grupo (leva o título do grupo em cima)?
  bool _startsGroup(List<AnalysisItem> items, int i) => _grouped && (i == 0 || items[i - 1].group != items[i].group);

  Widget _summary(List<AnalysisItem> items) {
    final l = context.l10n;
    var text = widget.mode == ItemsMode.large
        ? l.analysisLargeSummary(_total, formatBytes(widget.minBytes), formatBytes(_bytes))
        : '${l.nItems(_total)} • ${formatBytes(_bytes)}';
    if (widget.mode == ItemsMode.duplicates) {
      final total = items.fold<int>(0, (s, i) => s + i.size);
      final onePerGroup = {for (final i in items) i.group: i.size}; // o que sobra mantendo 1 cópia
      final waste = total - onePerGroup.values.fold<int>(0, (s, v) => s + v);
      text = '${l.nGroups(onePerGroup.length)} • ${l.analysisCanBeFreed(formatBytes(waste))}';
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
    );
  }

  Widget _tile(List<AnalysisItem> items, int index) {
    final i = items[index];
    final scheme = Theme.of(context).colorScheme;
    final selected = _selected.contains(i.path);
    final dupHeader = _startsGroup(items, index);
    final keep = widget.mode == ItemsMode.duplicates && _keepers[i.group] == i.path;
    final meta = [
      if (!i.isDir) formatBytes(i.size),
      if (i.modified != null) formatRelativeDate(i.modified!),
      AppState.instance.friendlyPath(parentOf(i.path)),
    ].join(' • ');
    final tile = ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 24), // espaço para o polegar da rolagem
      selected: selected,
      selectedTileColor: scheme.secondaryContainer,
      leading: FileIcon(path: i.path, isDir: i.isDir),
      title: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: i.snippet == null
          ? Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis)
          : Text('${i.snippet}\n$meta', maxLines: 3, overflow: TextOverflow.ellipsis),
      isThreeLine: i.snippet != null,
      trailing: keep
          ? Chip(
              label: Text(context.l10n.analysisOriginal),
              visualDensity: VisualDensity.compact,
              side: BorderSide.none,
              backgroundColor: scheme.primaryContainer,
            )
          : Checkbox(shape: const CircleBorder(), value: selected, onChanged: (_) => _toggle(i.path)),
      onTap: () => _open(i),
      onLongPress: () => _toggle(i.path),
    );
    if (!dupHeader) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Text(
            widget.mode == ItemsMode.similar
                ? context.l10n.analysisSimilarGroup(i.count, '${i.group}')
                : context.l10n.analysisDuplicateGroup(i.count, '${i.group}', formatBytes(i.size)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
          ),
        ),
        tile,
      ],
    );
  }

  Widget _gridTile(AnalysisItem i) {
    final selected = _selected.contains(i.path);
    return GestureDetector(
      onTap: () => _open(i),
      onLongPress: () => _toggle(i.path),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FileIcon(path: i.path, isDir: false, size: 120),
          if (selected)
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: .45),
                borderRadius: BorderRadius.circular(36),
              ),
              child: const Icon(Icons.check_circle_rounded, color: Colors.white, size: 36),
            ),
        ],
      ),
    );
  }
}
