import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/insights_service.dart';
import '../../core/job_builders.dart';
import '../../core/jobs.dart';
import '../../core/search_filter.dart';
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../browser/entry_actions.dart';
import '../browser/entry_more_actions.dart';
import '../shell.dart';
import '../widgets/common.dart';
import 'search_filter_bar.dart';

enum ItemsMode { search, kind, large, duplicates, recent }

/// Executa uma varredura em segundo plano e mostra os resultados com seleção e exclusão.
class ItemsPage extends StatefulWidget {
  const ItemsPage._(
    this.mode,
    this.root,
    this.title,
    this.subtitle,
    this.starter, {
    this.kind,
    this.filtered,
    this.live = false,
  });

  /// Busca por nome com filtros (tipo, tamanho, data) numa fileira de chips acima dos resultados.
  /// Dentro de uma pasta já indexada consulta o índice; fora dele percorre o disco.
  factory ItemsPage.search(String dir, String query) {
    Job<List<AnalysisItem>> run(OnProgress p, SearchFilter f) => StorageIndexService.instance.indexFor(dir) != null
        ? indexJob(dir, (i) => i.search(dir, query, filter: f), p)
        : searchJob(dir, query, p, filter: f);
    return ItemsPage._(
      ItemsMode.search,
      dir,
      'Busca: "$query"',
      baseName(dir),
      (p) => run(p, const SearchFilter()),
      filtered: run,
    );
  }

  factory ItemsPage.kind(String root, FileKind kind) => ItemsPage._(
    ItemsMode.kind,
    root,
    kind.label,
    'Mais recentes primeiro',
    (p) {
      // Como nas galerias: pastas com .nomedia (miniaturas, figurinhas, cache de apps) ficam de fora.
      // Lido aqui: a consulta roda num isolate, onde o AppState não está carregado.
      final skipNomedia =
          AppState.instance.settings.respectNomedia &&
          const {FileKind.image, FileKind.video, FileKind.audio}.contains(kind);
      return indexJob(root, (i) => i.filesOfKind(root, kind, skipNomedia: skipNomedia), p);
    },
    kind: kind,
    live: true,
  );

  factory ItemsPage.content(String dir, String query) => ItemsPage._(
    ItemsMode.search,
    dir,
    'Conteúdo: "$query"',
    'Arquivos de texto em ${baseName(dir)}',
    (p) => contentSearchJob(dir, query, p),
  );

  factory ItemsPage.recent(String root, {int days = 7}) => ItemsPage._(
    ItemsMode.recent,
    root,
    'Recentes',
    'Alterados nos últimos $days dias',
    (p) => indexJob(root, (i) => i.recent(root, days), p),
    live: true,
  );

  factory ItemsPage.large(String root, {int minBytes = 100 * 1024 * 1024}) => ItemsPage._(
    ItemsMode.large,
    root,
    'Arquivos grandes',
    'Com ${formatBytes(minBytes)} ou mais',
    (p) => indexJob(root, (i) => i.largest(root, minBytes: minBytes, limit: 10000), p),
    live: true,
  );

  factory ItemsPage.duplicates(String root) => ItemsPage._(
    ItemsMode.duplicates,
    root,
    'Duplicados',
    'Conteúdo idêntico (SHA-256)',
    (p) => indexDuplicatesJob(root, p),
  );

  /// Lista já calculada (ex.: recomendações da Análise), com seleção e exclusão. [kind] imagem = grade.
  factory ItemsPage.list(String root, String title, String subtitle, List<AnalysisItem> items, {FileKind? kind}) =>
      ItemsPage._(ItemsMode.recent, root, title, subtitle, (_) => Job.wrap(Future.value(items)), kind: kind);

  final ItemsMode mode;
  final String root;
  final String title;
  final String subtitle;
  final FileKind? kind;
  final Job<List<AnalysisItem>> Function(OnProgress) starter;
  final Job<List<AnalysisItem>> Function(OnProgress, SearchFilter)? filtered;

  /// Resultado vem do índice: refaz a consulta quando ele é atualizado.
  final bool live;

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  Job<List<AnalysisItem>>? _job;
  List<AnalysisItem>? _items;
  String? _error;
  int _scanned = 0;
  final Set<String> _selected = {};

  bool get _gridMode => widget.kind == FileKind.image;
  Map<int, String> _keepers = const {};
  SearchFilter _filter = const SearchFilter();

  final _index = StorageIndexService.instance;
  StorageIndex? _seen;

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
    final filtered = widget.filtered;
    final job = filtered != null ? filtered(progress, _filter) : widget.starter(progress);
    _job = job;
    try {
      final items = await job.result;
      if (mounted) {
        setState(() {
          _items = items;
          if (widget.mode == ItemsMode.duplicates) _keepers = duplicateKeepers(items);
        });
        if (widget.mode == ItemsMode.duplicates) InsightsService.instance.confirmDuplicates(widget.root, items);
      }
    } on JobCancelled {
      // Saiu da tela: nada a fazer.
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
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
    final siblings = _gridMode ? _items!.map(_entry).toList() : const <FsEntry>[];
    openEntry(context, _entry(i), siblings: siblings);
  }

  void _toggle(String p) => setState(() => _selected.contains(p) ? _selected.remove(p) : _selected.add(p));

  Future<void> _delete(List<String> paths) async {
    if (await deleteFlow(context, paths)) {
      final gone = paths.toSet();
      setState(() {
        _items = _items!.where((i) => !gone.contains(i.path)).toList();
        if (widget.mode == ItemsMode.duplicates) {
          _items = _dropLonelyGroups(_items!);
          _keepers = duplicateKeepers(_items!);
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
    final plan = planDuplicateRemoval(_items!, selected: _selected);
    if (plan.isEmpty) {
      showSnack(context, 'Nada a remover: a cópia mais antiga de cada grupo é sempre mantida.');
      return;
    }
    final size = plan.fold<int>(0, (t, i) => t + i.size);
    final ok = await confirm(
      context,
      'Mover ${plural(plan.length, 'cópia', 'cópias')} para a lixeira?',
      'Libera ${formatBytes(size)}. Uma cópia de cada grupo é mantida, e tudo pode ser restaurado pela Lixeira.',
      ok: 'Mover',
    );
    if (!ok) return;
    final keepers = duplicateKeepers(_items!);
    final byPath = {for (final i in _items!) i.path: i};
    final moved = <String>[];
    var skipped = 0;
    for (final victim in plan) {
      // A análise pode estar velha: só remove se a cópia mantida e a vítima continuam iguais ao que foi medido.
      if (!await _unchanged(byPath[keepers[victim.group]]) || !await _unchanged(victim)) {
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
      _items = _dropLonelyGroups(_items!.where((i) => !gone.contains(i.path)).toList());
      _keepers = duplicateKeepers(_items!);
      _selected.clear();
    });
    showSnack(
      context,
      '${plural(moved.length, 'cópia', 'cópias')} na lixeira'
      '${skipped > 0 ? ' • $skipped ignoradas porque mudaram desde a análise' : ''}',
    );
  }

  Future<bool> _unchanged(AnalysisItem? item) async {
    if (item == null) return false;
    final st = await FileStat.stat(item.path);
    // O índice guarda o mtime em ms: compara na mesma precisão.
    return st.type == FileSystemEntityType.file &&
        st.size == item.size &&
        st.modified.millisecondsSinceEpoch == item.modified?.millisecondsSinceEpoch;
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final selecting = _selected.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              selecting ? plural(_selected.length, 'selecionado', 'selecionados') : widget.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              widget.subtitle,
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          if (items != null && items.isNotEmpty)
            IconButton(
              tooltip: _selected.length == items.length ? 'Limpar seleção' : 'Selecionar tudo',
              icon: Icon(_selected.length == items.length ? Icons.deselect_rounded : Icons.select_all_rounded),
              onPressed: () => setState(() {
                final all = _selected.length == items.length;
                _selected.clear();
                if (!all) _selected.addAll(items.map((i) => i.path));
              }),
            ),
          if (selecting)
            IconButton(
              tooltip: 'Compartilhar',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => shareEntries(items!.where((i) => _selected.contains(i.path)).map(_entry).toList()),
            ),
        ],
      ),
      bottomNavigationBar: selecting ? _selectionBar() : null,
      floatingActionButton: widget.mode == ItemsMode.duplicates && items != null && items.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _cleanDuplicates,
              icon: const Icon(Icons.auto_delete_rounded),
              label: Text(selecting ? 'Remover cópias selecionadas' : 'Remover cópias extras'),
            )
          : null,
      body: widget.filtered == null
          ? _body(items)
          : Column(
              children: [
                SearchFilterBar(filter: _filter, onChanged: _setFilter),
                Expanded(child: _body(items)),
              ],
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
          action(Icons.drive_file_move_rounded, 'Mover para', () async {
            await copyToFlow(context, paths, move: true);
            if (mounted) setState(_selected.clear); // o índice atualiza a lista quando a transferência terminar
          }),
          action(Icons.delete_outline_rounded, 'Excluir', () => _delete(paths)),
        ],
      ),
    );
  }

  Widget _body(List<AnalysisItem>? items) {
    if (_error != null) {
      return EmptyState(icon: Icons.error_outline_rounded, title: 'Falha na análise', message: _error);
    }
    if (items == null) {
      return EmptyState(
        icon: Icons.manage_search_rounded,
        title: 'Analisando…',
        message: '${plural(_scanned, 'arquivo', 'arquivos')} verificados',
        action: const SizedBox(width: 200, child: LinearProgressIndicator()),
      );
    }
    if (items.isEmpty) return const EmptyState(icon: Icons.check_circle_outline_rounded, title: 'Nada encontrado');
    final total = items.fold<int>(0, (s, i) => s + i.size);
    final header = _summary(items, total);
    if (_gridMode) {
      return CustomScrollView(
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
              itemBuilder: (_, i) => _gridTile(items[i]),
            ),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: items.length + 1,
      itemBuilder: (_, i) => i == 0 ? header : _tile(items, i - 1),
    );
  }

  Widget _summary(List<AnalysisItem> items, int total) {
    var text = widget.mode == ItemsMode.large
        ? '${plural(items.length, 'arquivo', 'arquivos')} ${widget.subtitle.replaceFirst('Com', 'com')} • '
              '${formatBytes(total)} no total'
        : '${plural(items.length, 'item', 'itens')} • ${formatBytes(total)}';
    if (widget.mode == ItemsMode.duplicates) {
      final onePerGroup = {for (final i in items) i.group: i.size}; // o que sobra mantendo 1 cópia
      final waste = total - onePerGroup.values.fold<int>(0, (s, v) => s + v);
      text = '${plural(onePerGroup.length, 'grupo', 'grupos')} • ${formatBytes(waste)} podem ser liberados';
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }

  Widget _tile(List<AnalysisItem> items, int index) {
    final i = items[index];
    final scheme = Theme.of(context).colorScheme;
    final selected = _selected.contains(i.path);
    final dupHeader = widget.mode == ItemsMode.duplicates && (index == 0 || items[index - 1].group != i.group);
    final keep = widget.mode == ItemsMode.duplicates && _keepers[i.group] == i.path;
    final meta = [
      if (!i.isDir) formatBytes(i.size),
      if (i.modified != null) formatRelativeDate(i.modified!),
      AppState.instance.friendlyPath(parentOf(i.path)),
    ].join(' • ');
    final tile = ListTile(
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
              label: const Text('Original'),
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
            'Grupo ${i.group} • ${i.count} cópias de ${formatBytes(i.size)}',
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
