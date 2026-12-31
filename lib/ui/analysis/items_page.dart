import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/albums.dart';
import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/collage.dart' show collageMax, collageMin;
import '../../core/content_hash.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/insights.dart';
import '../../core/insights_service.dart';
import '../../core/job_builders.dart';
import '../../core/jobs.dart';
import '../../core/music_library.dart';
import '../../core/search_filter.dart';

import '../../core/photo_index.dart';
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../../core/storage_report.dart';
import '../../core/tags.dart';
import '../../core/whatsapp.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart';
import '../browser/entry_more_actions.dart';
import '../shell.dart';
import '../tags/tag_widgets.dart';
import '../photos/collage_page.dart';
import '../photos/memory_page.dart';
import '../viewers/image_viewer.dart';
import '../viewers/music_library_page.dart';
import '../print/print_flow.dart';
import '../tips.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import '../widgets/run_each.dart';
import 'albums_page.dart';
import 'photo_grid.dart';
import 'list_tools.dart';
import 'search_filter_bar.dart';
import 'stage_view.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';
import '../widgets/drag_select.dart';
import 'recent_searches.dart';

enum ItemsMode { search, kind, large, duplicates, similar, recent, redundant }

/// Itens por página vindos do isolate do índice ("carregar mais" automático ao rolar).
const _pageSize = 500;

/// Lado de cada item aberto no visualizador a partir da grade (a lista inteira pode ter 300 mil).
const _siblingWindow = 250;

/// Página pedida: [limit] itens a partir de [offset], com o filtro e a ordem atuais ([sort] null = a da lista).
/// [query]: o texto da busca, nas páginas em que se digita.
typedef PageRequest = ({int offset, int limit, ItemSort? sort, SearchFilter filter, String query, OnProgress progress});
typedef ChunkFetch = Job<ItemsChunk> Function(PageRequest r);

Job<ItemsChunk> _page(String path, String key, Iterable<AnalysisItem> Function(StorageIndex) build, PageRequest r) =>
    indexPageJob(path, key, build, r.offset, r.limit, r.progress, sort: r.sort);

/// Lista calculada de uma vez (disco, hash, lista pronta) como uma única página.
Job<ItemsChunk> _whole(Job<List<AnalysisItem>> job) => Job.wrap(
  job.result.then((l) => (total: l.length, bytes: l.fold<int>(0, (s, i) => s + i.size), items: l)),
  onCancel: job.cancel,
);

// Montadores das listas do índice: funções de nível superior para que a closure que vai ao isolate
// só leve estes parâmetros.
Iterable<AnalysisItem> Function(StorageIndex) _searchList(String dir, String query, SearchFilter f) =>
    (i) => i.search(dir, query, filter: f);
Iterable<AnalysisItem> Function(StorageIndex) _kindList(
  String root,
  FileKind kind,
  bool skipNomedia,
  bool noStickers,
) =>
    (i) => i.filesOfKind(root, kind, skipNomedia: skipNomedia, skipStickers: noStickers);
Iterable<AnalysisItem> Function(StorageIndex) _recentList(String root, int days, SearchFilter f) =>
    (i) => filterRecent(i.recent(root, recentWindowDays(f, days)), f);
Iterable<AnalysisItem> Function(StorageIndex) _largeList(String root, int minBytes) =>
    (i) => largeFiles(i, root, minBytes: minBytes);
Iterable<AnalysisItem> Function(StorageIndex) _insightList(String root, RecKind kind) =>
    (i) => insightList(i, root, kind);
Iterable<AnalysisItem> Function(StorageIndex) _underList(String path) =>
    (i) => filesUnder(i, path);
Iterable<AnalysisItem> Function(StorageIndex) _waList(String root, WaKind kind) =>
    (i) => waFiles(i, root, kind);
Iterable<AnalysisItem> Function(StorageIndex) _waReceivedList(String root) =>
    (i) => waReceived(i, root);
Iterable<AnalysisItem> Function(StorageIndex) _waOldList(String root) =>
    (i) => waOld(i, root, DateTime.now());
Iterable<AnalysisItem> Function(StorageIndex) _waCopiesList(String root) =>
    (i) => waSameSize(i, root);
Iterable<AnalysisItem> Function(StorageIndex) _albumList(String dir, FileKind kind) =>
    (i) => albumItems(i, dir, kind);

List<AnalysisItem> Function(StorageIndex, QueryContext) _redundantList(String root) =>
    (i, _) => redundantFiles(i, root);
List<AnalysisItem> Function(StorageIndex, QueryContext) _apkList(String root) =>
    (i, _) => apkFiles(i.nodeAt(root)!, root).page(0, 300);

String _filterKey(SearchFilter f) =>
    '${f.kind?.name}:${f.minBytes}:${f.maxBytes}:${f.days?.from.millisecondsSinceEpoch}-${f.days?.to.millisecondsSinceEpoch}:'
    '${f.tag == null ? '' : '${f.tag}@${Tags.instance.revision}'}';

/// O filtro com os caminhos da etiqueta de agora, para levar ao isolate.
SearchFilter _tagged(SearchFilter f) => f.tag == null ? f : f.copyWith(tagged: Tags.instance.pathsOf(f.tag!));

// Nível superior: a closure vai para outro isolate.
Future<bool> _sameContent(String a, String b) => Isolate.run(() => sameBytes(a, b));
Future<List<AnalysisItem>> _stillRedundant(List<AnalysisItem> items) =>
    Isolate.run(() => items.where(stillRedundant).toList());

/// A página [names] da busca por nome e, depois do último nome, as fotos achadas pelo texto que está nelas.
Job<ItemsChunk> _withPhotoTexts(String dir, PageRequest r, Job<ItemsChunk> names) {
  if (!PhotoIndex.config.on || r.query.isEmpty) return names;
  Future<ItemsChunk> both() async {
    final found = await names.result;
    final List<AnalysisItem> photos;
    try {
      photos = await PhotoIndex.search(dir, r.query, _tagged(r.filter));
    } on Object catch (e) {
      debugPrint('Busca no texto das fotos: $e'); // os nomes achados continuam valendo
      return found;
    }
    final from = r.offset + found.items.length - found.total; // quantas fotos já foram entregues
    return (
      total: found.total + photos.length,
      bytes: found.bytes + photos.fold<int>(0, (s, i) => s + i.size),
      items: from < 0 ? found.items : [...found.items, ...photos.skip(from)],
    );
  }

  return Job.wrap(both(), onCancel: names.cancel);
}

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
    this.query,
    this.live = false,
    this.minBytes = 0,
    this.stage,
    this.partial = false,
  });

  /// Busca por nome enquanto se digita, com filtros (tipo, tamanho, data) numa fileira de chips acima dos resultados.
  /// Sem [query] abre com o teclado e as últimas buscas.
  /// Dentro de uma pasta já indexada consulta o índice; fora dele percorre o disco.
  factory ItemsPage.search(String dir, [String query = '']) => ItemsPage._(
    ItemsMode.search,
    dir,
    currentL10n.searchIn(AppState.instance.displayName(dir)),
    '',
    (r) => _withPhotoTexts(
      dir,
      r,
      StorageIndexService.instance.indexFor(dir) != null
          ? _page(
              dir,
              'search:$dir:${r.query}:${_filterKey(r.filter)}',
              _searchList(dir, r.query, _tagged(r.filter)),
              r,
            )
          : _whole(searchJob(dir, r.query, r.progress, filter: _tagged(r.filter))),
    ),
    filterable: true,
    query: query,
  );

  factory ItemsPage.kind(String root, FileKind kind) {
    // Como nas galerias: pastas com .nomedia (miniaturas, figurinhas, cache de apps) ficam de fora.
    // Lido aqui: a consulta roda no isolate do índice, onde o AppState não está carregado.
    final skipNomedia =
        AppState.instance.settings.respectNomedia &&
        const {FileKind.image, FileKind.video, FileKind.audio}.contains(kind);
    final noStickers = kind == FileKind.image && AppState.instance.settings.hideStickers;
    final key = 'kind:$root:${kind.name}:$skipNomedia:$noStickers';
    return ItemsPage._(
      ItemsMode.kind,
      root,
      kind.label,
      currentL10n.analysisNewestFirst,
      (r) => _page(root, key, _kindList(root, kind, skipNomedia, noStickers), r),
      kind: kind,
      live: true,
    );
  }

  factory ItemsPage.content(String dir, String query) => ItemsPage._(
    ItemsMode.search,
    dir,
    currentL10n.analysisContentTitle(query),
    currentL10n.analysisTextFilesIn(baseName(dir)),
    (r) => _whole(contentSearchJob(dir, query, r.progress)),
  );

  factory ItemsPage.recent(String root, {int days = 7}) => ItemsPage._(
    ItemsMode.recent,
    root,
    currentL10n.analysisRecent,
    currentL10n.analysisChangedInDays(days),
    (r) => _page(root, 'recent:$root:$days:${_filterKey(r.filter)}', _recentList(root, days, _tagged(r.filter)), r),
    filterable: true,
    live: true,
  );

  factory ItemsPage.large(String root, {int minBytes = 100 * 1024 * 1024}) => ItemsPage._(
    ItemsMode.large,
    root,
    currentL10n.analysisToolLarge,
    currentL10n.analysisSizeOrMore(formatBytes(minBytes)),
    (r) => _page(root, 'large:$root:$minBytes', _largeList(root, minBytes), r),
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
      (r) => _whole(indexDuplicatesJob(root, r.progress, (s) => stage.value = s)),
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
      (r) => _whole(indexSimilarImagesJob(root, r.progress, (s) => stage.value = s)),
      stage: stage,
    );
  }

  /// Lista já calculada (ex.: lixeira, APKs instalados), com seleção e exclusão. [kind] imagem = grade.
  factory ItemsPage.list(
    String root,
    String title,
    String subtitle,
    List<AnalysisItem> items, {
    FileKind? kind,
    @visibleForTesting ItemsMode mode = ItemsMode.recent,
  }) => ItemsPage._(mode, root, title, subtitle, (_) => _whole(Job.wrap(Future.value(items))), kind: kind);

  /// Temporários, logs, arquivos e pastas vazios.
  factory ItemsPage.redundant(String root) => ItemsPage._(
    ItemsMode.redundant,
    root,
    currentL10n.analysisRedundantFiles,
    currentL10n.analysisRedundantHint,
    (r) => _whole(StorageIndexService.instance.queryJob(root, _redundantList(root), onProgress: r.progress)),
  );

  /// Um tipo de arquivo guardado pelo WhatsApp (comum e Business juntos), maiores primeiro.
  factory ItemsPage.whatsApp(String root, WaKind kind, String title, String subtitle) => ItemsPage._(
    ItemsMode.recent,
    root,
    title,
    subtitle,
    (r) => _page(root, 'wa:$root:${kind.name}', _waList(root, kind), r),
    kind: kind == WaKind.photos ? FileKind.image : null,
    live: true,
  );

  /// As fotos e os vídeos que chegaram pelo WhatsApp, numa galeria só.
  factory ItemsPage.whatsAppReceived(String root) => ItemsPage._(
    ItemsMode.recent,
    root,
    'WhatsApp',
    currentL10n.simpleWhatsApp,
    (r) => _page(root, 'wareceived:$root', _waReceivedList(root), r),
    kind: FileKind.image,
    live: true,
  );

  factory ItemsPage.whatsAppOld(String root) => ItemsPage._(
    ItemsMode.recent,
    root,
    currentL10n.waOld,
    currentL10n.waCleanTitle,
    (r) => _page(root, 'waold:$root', _waOldList(root), r),
    live: true,
  );

  factory ItemsPage.whatsAppCopies(String root) {
    final stage = ValueNotifier<StageProgress?>(null);
    return ItemsPage._(
      ItemsMode.duplicates,
      root,
      currentL10n.waCopies,
      currentL10n.waCleanTitle,
      (r) => _whole(indexDuplicatesJob(root, r.progress, (s) => stage.value = s, candidates: _waCopiesList(root))),
      stage: stage,
      partial: true,
    );
  }

  /// Fotos ou vídeos diretamente em [dir] (um álbum).
  factory ItemsPage.album(String root, String dir, FileKind kind, String title) => ItemsPage._(
    ItemsMode.recent,
    root,
    title,
    currentL10n.analysisNewestFirst,
    (r) => _page(dir, 'album:$dir:${kind.name}', _albumList(dir, kind), r),
    kind: kind,
    live: true,
  );

  /// Arquivos .apk cujo app já está no aparelho.
  factory ItemsPage.installedApks(String root) => ItemsPage._(
    ItemsMode.recent,
    root,
    currentL10n.analysisRecInstalledApks,
    currentL10n.analysisRecInstalledApksWhy,
    (r) => _whole(Job.wrap(_findInstalledApks(root, r.progress))),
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
    (r) => _page(root, 'rec:$root:${rec.name}', _insightList(root, rec), r),
    kind: kind,
    live: true,
  );

  /// Arquivos sob [path] (ex.: uma subpasta do WhatsApp), maiores primeiro.
  factory ItemsPage.under(String root, String path, String title, String subtitle) => ItemsPage._(
    ItemsMode.recent,
    root,
    title,
    subtitle,
    (r) => _page(path, 'under:$path', _underList(path), r),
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
  final String? query; // não nulo: tela de busca, com o campo no lugar do título

  /// Resultado vem do índice: refaz a consulta quando ele é atualizado.
  final bool live;

  /// Tamanho mínimo da lista de arquivos grandes (para o resumo).
  final int minBytes;

  /// Duplicados de só algumas pastas: não se guardam nem valem como a lista do aparelho inteiro.
  final bool partial;

  /// Etapa atual das análises demoradas (duplicados, semelhantes).
  final ValueNotifier<StageProgress?>? stage;

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  /// Mostra ou esconde as pastas de figurinhas em Imagens: grava a escolha e reabre a lista.
  Widget _stickersButton() {
    final app = AppState.instance;
    final hidden = app.settings.hideStickers;
    return IconButton(
      tooltip: hidden ? context.l10n.analysisShowStickers : context.l10n.analysisHideStickers,
      isSelected: hidden,
      icon: const LineIcon(Icons.emoji_emotions_outlined),
      selectedIcon: const LineIcon(Icons.emoji_emotions_rounded),
      onPressed: () {
        app.updateSettings(app.settings.copyWith(hideStickers: !hidden));
        showSnack(context, hidden ? context.l10n.analysisStickersShown : context.l10n.analysisStickersHidden);
        Navigator.of(
          context,
        ).pushReplacement(PageRouteBuilder<void>(pageBuilder: (_, _, _) => ItemsPage.kind(widget.root, widget.kind!)));
      },
    );
  }

  /// Último resultado das análises demoradas: quem sai da tela sem querer o encontra ao voltar, enquanto o índice
  /// for o mesmo.
  static final _kept = <ItemsMode, (String root, IndexInfo? index, ItemsChunk chunk)>{};

  Job<ItemsChunk>? _job, _moreJob;
  List<AnalysisItem>? _items; // páginas já carregadas
  int _total = 0, _bytes = 0; // da lista inteira
  int _fetched = 0; // quantos já vieram, contando os excluídos depois: é a posição da próxima página
  final _gone = <String>{}; // excluídos aqui: o índice ainda os mostra por alguns segundos
  ItemSort? _sort;
  bool _stale = false; // o índice mudou durante uma seleção: refaz a consulta quando ela acabar
  String? _error;
  int _scanned = 0;
  final Set<String> _selected = {};

  bool get _gridMode => widget.kind == FileKind.image;
  bool get _gallery => _gridMode && widget.mode == ItemsMode.kind;
  Map<int, String> _keepers = const {};
  Set<String> _extras = const {}; // cópias fora a que fica em cada grupo: o que "selecionar tudo" marca
  Map<int, int> _groupSize = const {}; // cópias que ainda restam em cada grupo
  KeepRule _rule = KeepRule.oldest;
  String? _keepFolder;
  bool _cleaning = false; // removendo cópias: confere os bytes de cada uma

  bool get _grouped => widget.mode == ItemsMode.duplicates || widget.mode == ItemsMode.similar;

  /// Os grupos, a regra ou os itens mudaram: qual cópia fica em cada um e quais sobram.
  void _regroup() {
    final items = _items ?? const <AnalysisItem>[];
    _keepers = duplicateKeepers(items, rule: _rule, folder: _keepFolder);
    _groupSize = {};
    for (final i in items) {
      _groupSize[i.group] = (_groupSize[i.group] ?? 0) + 1;
    }
    _extras = {for (final i in planDuplicateRemoval(items, rule: _rule, folder: _keepFolder)) i.path};
  }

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
      _regroup();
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

  // ---- Busca enquanto se digita ----

  bool get _typed => widget.query != null;
  late final _text = TextEditingController(text: widget.query);
  late String _query = widget.query?.trim() ?? '';
  Timer? _typing;
  bool _busy = false;

  /// Nada pedido ainda: no lugar dos resultados ficam as últimas buscas.
  bool get _idle => _typed && _query.isEmpty && _filter.isEmpty;

  void _onText(String text) {
    _typing?.cancel();
    final q = text.trim();
    if (q.isEmpty) return _searchFor('');
    // Sem índice cada busca percorre o disco: espera a pessoa terminar a palavra.
    final wait = _index.indexFor(widget.root) != null ? 150 : 450;
    _typing = Timer(Duration(milliseconds: wait), () => _searchFor(q));
  }

  void _searchFor(String q) {
    _typing?.cancel();
    if (q == _query) return;
    setState(() {
      _query = q;
      _error = null;
      _scanned = 0;
      if (_idle) _items = null;
    });
    if (_idle) {
      _job?.cancel();
      _job = null;
      _busy = false;
    } else {
      _run(keepPosition: false); // os resultados de antes ficam na tela até os novos chegarem
    }
  }

  void _useSearch(String q) {
    _text.text = q;
    FocusManager.instance.primaryFocus?.unfocus();
    AppState.instance.addSearch(q);
    _searchFor(q);
  }

  /// A busca serviu para algo: entra nas últimas.
  void _remember() {
    if (_typed) AppState.instance.addSearch(_query);
  }

  Widget _searchField() => TextField(
    controller: _text,
    autofocus: _query.isEmpty,
    decoration: InputDecoration(hintText: widget.title, filled: false, border: InputBorder.none),
    textInputAction: TextInputAction.search,
    onChanged: _onText,
    onSubmitted: (q) {
      _searchFor(q.trim());
      _remember();
    },
  );

  final _index = StorageIndexService.instance;
  final _scroll = ScrollController();
  IndexInfo? _seen;

  @override
  void initState() {
    super.initState();
    if (_gridMode && widget.mode == ItemsMode.kind) _sort = ItemSort.newest; // galeria: mais recentes primeiro
    if (widget.live) {
      _seen = _index.indexFor(widget.root);
      _index.addListener(_onIndex);
    }
    if (!_idle) _run();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _text.dispose();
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
    if (first || _items == null) return;
    _selected.isEmpty ? _run() : _stale = true;
  }

  PageRequest _request(int offset, int limit, OnProgress progress) =>
      (offset: offset, limit: limit, sort: _sort, filter: _filter, query: _query, progress: progress);

  /// Com a lista toda aqui, ordena aqui mesmo: vale também para as que não vêm do índice.
  List<AnalysisItem> _arrange(List<AnalysisItem> items, int total) {
    final left = _gone.isEmpty ? items : items.where((i) => !_gone.contains(i.path)).toList();
    final sort = _sort;
    return sort == null || _grouped || items.length < total ? left : _sorted(left, sort);
  }

  /// As achadas pelo texto da foto continuam depois das achadas pelo nome, seja qual for a ordem.
  List<AnalysisItem> _sorted(List<AnalysisItem> items, ItemSort sort) => !_typed
      ? sortItems(items, sort)
      : [
          ...sortItems([
            for (final i in items)
              if (i.snippet == null) i,
          ], sort),
          ...sortItems([
            for (final i in items)
              if (i.snippet != null) i,
          ], sort),
        ];

  void _setSort(ItemSort sort) {
    final items = _items!, all = items.length >= _total;
    setState(() {
      _sort = sort;
      if (all) _items = _sorted(items, sort);
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (!all) _run(keepPosition: false);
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
    if (!_idle) _run();
  }

  Future<void> _run({bool keepPosition = true}) async {
    _stale = false;
    void progress(int n) {
      if (mounted) setState(() => _scanned = n);
    }

    _job?.cancel();
    _moreJob?.cancel();
    _moreJob = null;
    final kept = widget.partial ? null : _kept[widget.mode];
    final reuse = kept != null && kept.$1 == widget.root && identical(kept.$2, _index.indexFor(widget.root));
    // Refazendo: traz tudo o que já estava na tela, para a lista não pular para o começo.
    final limit = keepPosition ? max(_pageSize, _items?.length ?? 0) : _pageSize;
    final job = _job = reuse ? Job.wrap(Future.value(kept.$3)) : widget.fetch(_request(0, limit, progress));
    if (_typed) setState(() => _busy = true);
    try {
      final chunk = await job.result;
      if (!identical(job, _job)) return; // já se pediu outra coisa
      if (_grouped && !widget.partial) _kept[widget.mode] = (widget.root, _index.indexFor(widget.root), chunk);
      if (mounted) {
        setState(() {
          final left = _arrange(chunk.items, chunk.total);
          final hidden = {for (final i in chunk.items) i.path: i.size}..removeWhere((p, _) => !_gone.contains(p));
          _items = left;
          _fetched = chunk.items.length;
          _total = chunk.total - hidden.length;
          _bytes = chunk.bytes - hidden.values.fold(0, (s, b) => s + b);
          if (_grouped) _regroup();
        });
        if (!keepPosition && _scroll.hasClients) _scroll.jumpTo(0);
        if (widget.mode == ItemsMode.duplicates && !widget.partial) {
          InsightsService.instance.confirmDuplicates(widget.root, chunk.items);
        }
      }
    } on JobCancelled {
      // Saiu da tela ou pediu outra coisa: nada a fazer.
    } catch (e) {
      if (mounted && identical(job, _job)) setState(() => _error = '$e');
    } finally {
      if (mounted && _busy && identical(job, _job)) setState(() => _busy = false);
    }
  }

  /// Próxima página, quando a rolagem chega perto do fim do que já veio.
  Future<void> _more([int limit = _pageSize]) async {
    final have = _items;
    if (have == null || _moreJob != null || have.length >= _total) return;
    final job = _moreJob = widget.fetch(_request(_fetched, limit, (_) {}));
    try {
      final chunk = await job.result;
      if (mounted && identical(_moreJob, job) && identical(_items, have)) {
        final known = {for (final i in have) i.path, ..._gone};
        setState(() {
          _fetched += chunk.items.length;
          _items = [...have, ...chunk.items.where((i) => !known.contains(i.path))];
          if (chunk.items.isEmpty) _total = _items!.length; // a lista encolheu: não há mais páginas
        });
      }
    } on JobCancelled {
      // Lista refeita ou tela fechada.
    } catch (e) {
      if (mounted) showSnack(context, context.l10n.analysisLoadMoreFailed(describeError(e)));
    } finally {
      if (identical(_moreJob, job)) _moreJob = null;
    }
  }

  FsEntry _entry(AnalysisItem i) =>
      FsEntry(path: i.path, isDir: i.isDir, size: i.size, modified: i.modified ?? DateTime.now());

  /// Fotos com coração; as que sumiram do disco ficam de fora.
  // shortcut: mover ou renomear a foto por fora do app perde o coração; seguir o arquivo se alguém pedir.
  Future<void> _openFavorites() async {
    final items = <AnalysisItem>[];
    for (final path in AppState.instance.favoritePhotos) {
      final st = await FileStat.stat(path);
      if (st.type != FileSystemEntityType.file) continue;
      items.add(AnalysisItem(path: path, size: st.size, modified: st.modified));
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ItemsPage.list(
          widget.root,
          context.l10n.galleryFavorites,
          context.l10n.galleryFavoritesHint,
          items,
          kind: FileKind.image,
        ),
      ),
    );
  }

  void _open(AnalysisItem i) {
    if (_selected.isNotEmpty) return _toggle(i.path);
    _remember();
    // Redundantes: sair para a pasta jogaria fora a análise só para mostrar uma pasta vazia.
    if (i.isDir && widget.mode == ItemsMode.redundant) return showEntryMenu(context, _entry(i)).ignore();
    if (i.isDir) {
      Navigator.pop(context);
      Nav.instance.openFolder(i.path);
      return;
    }
    if (i.marks.isNotEmpty) {
      final photos = [
        for (final p in _items!)
          if (p.marks.isNotEmpty) p,
      ];
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ImageViewer(
            paths: [for (final p in photos) p.path],
            initial: i.path,
            marks: {for (final p in photos) p.path: p.marks},
          ),
        ),
      );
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

  /// Tira [gone] do que já foi carregado (e dos totais da lista inteira). O que não deu para apagar continua marcado.
  void _drop(Set<String> gone) {
    final removed = _items!.where((i) => gone.contains(i.path)).toList();
    _gone.addAll(gone);
    _selected.removeAll(gone);
    _items = _items!.where((i) => !gone.contains(i.path)).toList();
    _total -= removed.length;
    _bytes -= removed.fold<int>(0, (s, i) => s + i.size);
    if (!_grouped) return;
    final left = _items = _dropLonelyGroups(_items!);
    _selected.retainAll(left.map((i) => i.path).toSet());
    _total = left.length;
    _bytes = left.fold(0, (s, i) => s + i.size);
    _regroup();
    // Quem sair e voltar antes de o índice se atualizar não revê o que apagou.
    if (!widget.partial) {
      _kept[widget.mode] = (widget.root, _index.indexFor(widget.root), (total: _total, bytes: _bytes, items: left));
    }
  }

  /// Depois de mover: tira da lista o que saiu do lugar (as listas que não seguem o índice ficariam velhas).
  void _dropMissing(List<String> paths) {
    if (!mounted || _items == null) return;
    final gone = {
      for (final p in paths)
        if (FileSystemEntity.typeSync(p, followLinks: false) == FileSystemEntityType.notFound) p,
    };
    if (gone.isNotEmpty) setState(() => _drop(gone));
  }

  /// "Selecionar tudo": a lista inteira, e não só o que já foi carregado; nos grupos, tudo menos a cópia que fica.
  Future<void> _selectAll() async {
    if (_grouped) return setState(() => _selected.addAll(_extras));
    final want = min(_total, selectAllMax) - _items!.length;
    if (want > 0) {
      _moreJob?.cancel();
      _moreJob = null;
      await _more(want);
    }
    if (!mounted) return;
    setState(() => _selected.addAll(_items!.take(selectAllMax).map((i) => i.path)));
    noteSelectLimit(context, _total);
  }

  int _selectedBytes(List<AnalysisItem>? items) =>
      (items ?? const <AnalysisItem>[]).where((i) => _selected.contains(i.path)).fold(0, (s, i) => s + i.size);

  bool get _allSelected =>
      _selected.isNotEmpty && (_grouped ? _selected.containsAll(_extras) : _selected.length >= _total);

  Future<void> _delete(List<String> paths) async {
    var targets = paths;
    if (_grouped) {
      final lost = groupsWithoutSurvivor(_items!, paths.toSet());
      // Sobra uma cópia em cada grupo: confere os bytes e usa a lixeira, como "Remover cópias".
      if (lost == 0 && widget.mode == ItemsMode.duplicates) return _cleanDuplicates();
      if (lost > 0) {
        final l = context.l10n;
        final sure = await confirm(
          context,
          l.analysisAllCopiesTitle,
          l.analysisAllCopiesMessage(lost),
          ok: l.analysisAllCopiesAction,
          destructive: true,
        );
        if (!sure || !mounted) return;
      }
    }
    if (widget.mode == ItemsMode.redundant) {
      final still = await _stillRedundant(_items!.where((i) => _selected.contains(i.path)).toList());
      if (!mounted) return;
      targets = [for (final i in still) i.path];
      final changed = paths.toSet().difference(targets.toSet());
      if (changed.isNotEmpty) {
        showSnack(context, context.l10n.analysisChangedSkipped(changed.length));
        setState(() => _drop(changed));
      }
    }
    final gone = await deleteFlow(context, targets);
    if (gone.isNotEmpty && mounted) setState(() => _drop(gone));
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
    if (!ok || !mounted) return;
    final keepers = _keepers;
    setState(() => _cleaning = true);
    final r = await runEach(context, context.l10n.trashMoving, plan, (victim, _) async {
      // A análise pode estar velha, e ela compara resumos do conteúdo: só remove se, agora, os dois arquivos têm
      // mesmo os mesmos bytes.
      final keeper = keepers[victim.group];
      if (keeper == null || !await _sameContent(keeper, victim.path)) return false;
      await AppState.instance.trash.moveToTrash(victim.path); // sempre lixeira, mesmo com ela desligada
      return true;
    });
    final gone = {for (final i in r.done) i.path};
    StorageIndexService.instance.markDirty(gone);
    if (!mounted) return;
    setState(() {
      _cleaning = false;
      _drop(gone);
      _selected.clear();
    });
    final done = context.l10n.analysisCopiesTrashed(gone.length);
    showSnack(
      context,
      [
        done,
        if (r.skipped > 0) context.l10n.analysisCopiesSkipped(r.skipped),
        if (r.failed > 0) context.l10n.analysisInUseSkipped(r.failed),
      ].join(' · '),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final selecting = _selected.isNotEmpty;
    if (_stale && !selecting) {
      _stale = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _run();
      });
    }
    return PopScope(
      // "Voltar" com itens marcados só desmarca: sair perderia uma análise de minutos.
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_selected.clear);
      },
      child: Scaffold(
        appBar: AppBar(
          title: _typed && !selecting
              ? _searchField()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selecting
                          ? '${context.l10n.nSelected(_selected.length)} · ${formatBytes(_selectedBytes(items))}'
                          : widget.title,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      _sort?.label ?? widget.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
          actions: [
            if (_typed && !selecting)
              ValueListenableBuilder(
                valueListenable: _text,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: context.l10n.clear,
                        icon: const LineIcon(Icons.close_rounded),
                        onPressed: () {
                          _text.clear();
                          _searchFor('');
                        },
                      ),
              ),
            if (!selecting && _gallery) ...[
              _stickersButton(),
              IconButton(
                tooltip: context.l10n.galleryFavorites,
                icon: const LineIcon(Icons.favorite_rounded),
                onPressed: _openFavorites,
              ),
            ],
            if (!selecting &&
                widget.mode == ItemsMode.kind &&
                (widget.kind == FileKind.image || widget.kind == FileKind.video))
              IconButton(
                tooltip: context.l10n.analysisAlbums,
                icon: const LineIcon(Icons.photo_album_rounded),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AlbumsPage(root: widget.root, kind: widget.kind!),
                  ),
                ),
              ),
            if (!selecting && widget.mode == ItemsMode.kind && widget.kind == FileKind.audio && musicLibrarySupported)
              for (final byAlbum in const [false, true])
                IconButton(
                  tooltip: byAlbum ? context.l10n.musicAlbums : context.l10n.musicArtists,
                  icon: LineIcon(byAlbum ? Icons.album_rounded : Icons.person_rounded),
                  onPressed: () =>
                      Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => MusicLibraryPage(byAlbum: byAlbum))),
                ),
            if (!selecting && widget.mode == ItemsMode.duplicates && items != null && items.isNotEmpty)
              PopupMenuButton<KeepRule>(
                tooltip: context.l10n.analysisWhichCopyToKeep,
                icon: const LineIcon(Icons.rule_rounded),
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
                icon: const LineIcon(Icons.rule_rounded),
                onSelected: _selectExcept,
                itemBuilder: (_) => [
                  PopupMenuItem(enabled: false, child: Text(context.l10n.analysisSelectExcept)),
                  for (final r in const [KeepRule.largest, KeepRule.smallest, KeepRule.newest, KeepRule.oldest])
                    PopupMenuItem(value: r, child: Text(r.label)),
                ],
              ),
            if (!_grouped && !selecting && items != null && items.length > 1)
              SortButton(value: _sort, onChanged: _setSort),
            // Nas fotos e na busca a barra já está cheia: este entra com a seleção.
            if (items != null && items.isNotEmpty && (selecting || !_gallery && !_typed))
              IconButton(
                tooltip: _allSelected ? context.l10n.analysisClearSelection : context.l10n.analysisSelectAll,
                icon: LineIcon(_allSelected ? Icons.deselect_rounded : Icons.select_all_rounded),
                onPressed: () => _allSelected ? setState(_selected.clear) : _selectAll(),
              ),
            if (selecting)
              IconButton(
                tooltip: context.l10n.tags,
                icon: const LineIcon(Icons.sell_rounded),
                onPressed: () async {
                  final done = await showTagSheet(context, _selected.toList());
                  if (!done || !mounted) return;
                  setState(_selected.clear);
                  if (_filter.tag != null) _run().ignore(); // quem perdeu a etiqueta sai da lista
                },
              ),
            if (selecting)
              IconButton(
                tooltip: context.l10n.share,
                icon: const LineIcon(Icons.share_rounded),
                onPressed: () => shareEntries(
                  items!.where((i) => _selected.contains(i.path)).map(_entry).toList(),
                  context: context,
                ),
              ),
          ],
        ),
        bottomNavigationBar: selecting ? _selectionBar() : null,
        floatingActionButton: widget.mode == ItemsMode.duplicates && items != null && items.isNotEmpty
            ? FloatingActionButton.extended(
                onPressed: _cleaning ? null : _cleanDuplicates,
                icon: _cleaning
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const LineIcon(Icons.auto_delete_rounded),
                label: Text(
                  selecting ? context.l10n.analysisRemoveSelectedCopies : context.l10n.analysisRemoveExtraCopies,
                ),
              )
            : null,
        body: !widget.filterable
            ? widget.mode == ItemsMode.kind && widget.kind == FileKind.image && !selecting
                  ? Column(
                      children: [
                        const TipCard(Tip.photos),
                        Expanded(child: _body(items)),
                      ],
                    )
                  : _body(items)
            : Column(
                children: [
                  SearchFilterBar(filter: _filter, onChanged: _setFilter),
                  if (_typed) SizedBox(height: 2, child: _busy ? const LinearProgressIndicator(minHeight: 2) : null),
                  if (_idle) const TipCard(Tip.dates),
                  Expanded(child: _body(items)),
                ],
              ),
      ),
    );
  }

  /// Como no ES: Mover para / Excluir na base da tela enquanto há seleção.
  Widget _selectionBar() {
    final paths = _selected.toList();
    return SafeArea(
      top: false,
      child: SelectionBar([
        (
          Icons.drive_file_move_rounded,
          context.l10n.analysisMoveTo,
          () async {
            final moved = await copyToFlow(context, paths, move: true, onFinished: () => _dropMissing(paths));
            if (moved && mounted) setState(_selected.clear);
          },
        ),
        if (paths.length >= collageMin &&
            paths.length <= collageMax &&
            paths.every((p) => collageExts.contains(extensionOf(p))))
          (Icons.auto_awesome_mosaic_rounded, context.l10n.collageTitle, () => openCollage(context, paths)),
        if (printable(paths)) (Icons.print_rounded, context.l10n.printTitle, () => printFlow(context, paths)),
        (Icons.delete_outline_rounded, context.l10n.delete, () => _delete(paths)),
      ]),
    );
  }

  Widget _body(List<AnalysisItem>? items) {
    if (_idle) return RecentSearches(onPick: _useSearch);
    if (_error != null) {
      return EmptyState(
        icon: Icons.error_outline_rounded,
        title: context.l10n.analysisFailedTitle,
        message: _error,
        action: FilledButton.tonal(onPressed: () => _setFilter(_filter), child: Text(context.l10n.retry)),
      );
    }
    if (items == null && _typed && _scanned == 0) return const SizedBox.shrink(); // o índice responde num instante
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
      return EmptyState(
        icon: _typed ? Icons.search_off_rounded : Icons.check_circle_outline_rounded,
        title: context.l10n.analysisNothingFound,
        message: _typed && _query.isNotEmpty && Platform.isAndroid && !PhotoIndex.config.on
            ? context.l10n.photoIndexTip
            : null,
        action: _typed && _query.isNotEmpty
            ? FilledButton.tonal(
                onPressed: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => ItemsPage.content(widget.root, _query))),
                child: Text(context.l10n.browserSearchContent),
              )
            : null,
      );
    }
    return _results(items);
  }

  Widget _counting() => EmptyState(
    icon: Icons.manage_search_rounded,
    title: context.l10n.analysisAnalyzing,
    message: context.l10n.analysisNFilesChecked(_scanned),
    action: const SizedBox(width: 200, child: LinearProgressIndicator()),
  );

  Widget _results(List<AnalysisItem> items) => DragSelect<String>(
    selected: _selected,
    keyAt: (i) => i < items.length ? items[i].path : null,
    onChanged: (next) => setState(
      () => _selected
        ..clear()
        ..addAll(next),
    ),
    // Nos grupos, passar por cima não marca a cópia que fica: sobraria nenhuma.
    skip: _grouped ? (i) => !_extras.contains(items[i].path) : null,
    child: _resultList(items),
  );

  Widget _resultList(List<AnalysisItem> items) {
    final header = _summary(items);
    if (_gridMode) {
      return _draggable(
        PhotoGrid(
          items: items,
          controller: _scroll,
          header: header,
          tile: _gridTile,
          onNearEnd: _more,
          byDate: _sort == ItemSort.newest || _sort == ItemSort.oldest,
          total: _total,
          onNeed: (index) => _more(index - _fetched + _pageSize),
        ),
      );
    }
    // Alturas conhecidas: arrastar até o fim de uma lista de milhares não monta os itens do caminho.
    final scaler = MediaQuery.textScalerOf(context);
    final line = scaler.scale(14) * 1.5, title = scaler.scale(16) * 1.5;
    final row = max(72.0, 18 + title + line), withSnippet = max(88.0, 18 + title + (_typed ? 2 : 3) * line);
    double height(int i) => i == 0
        ? 20 + line
        : (items[i - 1].snippet == null ? row : withSnippet) + (_startsGroup(items, i - 1) ? 20 + line : 0);
    return _draggable(
      ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: 96),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
    // Barra fácil de pegar no dedo: mais comprida e engrossa enquanto é arrastada.
    child: ScrollbarTheme(
      data: ScrollbarTheme.of(context).copyWith(
        thickness: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.dragged) ? 14 : 8),
        radius: const Radius.circular(8),
        minThumbLength: 56,
      ),
      child: Scrollbar(controller: _scroll, interactive: true, thumbVisibility: true, child: list),
    ),
  );

  /// O item abre um grupo (leva o título do grupo em cima)?
  bool _startsGroup(List<AnalysisItem> items, int i) =>
      _grouped && (i == 0 || items[i - 1].group != items[i].group) || _section(items, i) != null;

  /// Na busca, quando há fotos achadas pelo texto: o título em cima de cada parte.
  String? _section(List<AnalysisItem> items, int i) {
    if (!_typed || items.last.snippet == null) return null;
    if (items[i].snippet != null) {
      return i == 0 || items[i - 1].snippet == null ? context.l10n.photoIndexInPhotos : null;
    }
    return i == 0 ? context.l10n.photoIndexInNames : null;
  }

  Widget _summary(List<AnalysisItem> items) {
    final l = context.l10n;
    var text = widget.mode == ItemsMode.large
        ? l.analysisLargeSummary(_total, formatBytes(widget.minBytes), formatBytes(_bytes))
        : '${l.nItems(_total)} · ${formatBytes(_bytes)}';
    if (widget.mode == ItemsMode.duplicates) {
      final total = items.fold<int>(0, (s, i) => s + i.size);
      final onePerGroup = {for (final i in items) i.group: i.size}; // o que sobra mantendo 1 cópia
      final waste = total - onePerGroup.values.fold<int>(0, (s, v) => s + v);
      text = '${l.nGroups(onePerGroup.length)} · ${l.analysisCanBeFreed(formatBytes(waste))}';
    }
    final line = Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
    );
    if (!_gallery) return line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line,
        MemoryCard(root: widget.root),
      ],
    );
  }

  Widget _tile(List<AnalysisItem> items, int index) =>
      DragSelectItem(index: index, builder: (context, hold) => _heldTile(items, index, hold));

  Widget _heldTile(List<AnalysisItem> items, int index, VoidCallback hold) {
    final i = items[index];
    final scheme = Theme.of(context).colorScheme;
    final selected = _selected.contains(i.path);
    final dupHeader = _startsGroup(items, index);
    final keep = widget.mode == ItemsMode.duplicates && _keepers[i.group] == i.path;
    final meta = [
      // Na busca, a pasta é o que distingue um resultado do outro: na frente, onde não é cortada.
      if (_typed) AppState.instance.displayName(parentOf(i.path)),
      if (!i.isDir) formatBytes(i.size),
      if (i.modified != null) formatRelativeDate(i.modified!),
      if (!_typed) AppState.instance.friendlyPath(parentOf(i.path)),
    ].join(' · ');
    final tile = ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 24), // espaço para o polegar da rolagem
      selected: selected,
      selectedTileColor: scheme.secondaryContainer,
      leading: FileIcon(path: i.path, isDir: i.isDir, modified: i.modified),
      title: Row(
        children: [
          Flexible(child: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
          TagDots(i.path),
        ],
      ),
      subtitle: i.snippet == null
          ? Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis)
          : _typed
          ? _PhotoSnippet(i.snippet!, _query, meta)
          : Text('${i.snippet}\n$meta', maxLines: 3, overflow: TextOverflow.ellipsis),
      isThreeLine: i.snippet != null,
      trailing: keep
          ? Chip(
              label: Text(context.l10n.analysisOriginal),
              visualDensity: VisualDensity.compact,
              side: BorderSide.none,
              backgroundColor: scheme.primaryContainer,
            )
          : Checkbox(
              shape: const CircleBorder(),
              semanticLabel: i.name,
              value: selected,
              onChanged: (_) => _toggle(i.path),
            ),
      onTap: () => _open(i),
      onLongPress: hold,
    );
    if (!dupHeader) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Text(
            _section(items, index) ??
                (widget.mode == ItemsMode.similar
                    ? context.l10n.analysisSimilarGroup(_groupSize[i.group] ?? i.count, '${i.group}')
                    : context.l10n.analysisDuplicateGroup(
                        _groupSize[i.group] ?? i.count,
                        '${i.group}',
                        formatBytes(i.size),
                      )),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
          ),
        ),
        tile,
      ],
    );
  }

  Widget _gridTile(AnalysisItem i, int index) =>
      DragSelectItem(index: index, builder: (context, hold) => _heldGridTile(i, hold));

  Widget _heldGridTile(AnalysisItem i, VoidCallback hold) {
    final selected = _selected.contains(i.path);
    return Semantics(
      label: i.name,
      selected: selected,
      image: true,
      child: GestureDetector(
        onTap: () => _open(i),
        onLongPress: hold,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FileIcon(path: i.path, isDir: false, size: 120),
            ListenableBuilder(
              listenable: AppState.instance,
              builder: (_, _) => AppState.instance.isFavoritePhoto(i.path)
                  ? const Align(
                      alignment: Alignment.bottomLeft,
                      child: Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.favorite_rounded,
                          color: Colors.white,
                          size: 18,
                          shadows: [Shadow(blurRadius: 4)],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            if (selected)
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: .45),
                  borderRadius: BorderRadius.circular(14), // o canto da miniatura
                ),
                child: const LineIcon(Icons.check_circle_rounded, color: Colors.white, size: 36),
              ),
          ],
        ),
      ),
    );
  }
}

/// O trecho achado na foto, com as palavras buscadas em destaque, e embaixo a pasta e a data.
class _PhotoSnippet extends StatelessWidget {
  const _PhotoSnippet(this.text, this.query, this.meta);
  final String text, query, meta;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final strong = TextStyle(color: scheme.primary, fontWeight: FontWeight.w700), spans = <TextSpan>[];
    var at = 0;
    for (final (a, b) in wordRanges(text, query)) {
      spans
        ..add(TextSpan(text: text.substring(at, a)))
        ..add(TextSpan(text: text.substring(a, b), style: strong));
      at = b;
    }
    spans.add(TextSpan(text: text.substring(at)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(children: spans),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: scheme.onSurface),
        ),
        Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}
