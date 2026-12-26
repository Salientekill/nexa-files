import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart' show ChangeNotifier, IconData, Icons;

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../core/name_query.dart';
import '../../core/moved_paths.dart';
import '../../core/transfer.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart' show volumeIcon;
import '../../core/error_reason.dart';
import '../widgets/error_text.dart';

class BrowserTab {
  /// [root]: o local que abriu a aba (um armazenamento, uma pasta do menu); dá o nome a ela e não muda ao entrar
  /// nas pastas.
  BrowserTab(this.path, {String? root}) : root = root ?? _placeOf(path);

  String path;
  String root;
  final List<String> history = [];
  final List<String> forward = []; // "Avançar": pastas de onde se voltou
  List<FsEntry> entries = const [];
  bool loading = false;
  String? error;
  final Set<String> selected = {};
  String? anchor; // último item marcado/desmarcado: ponta fixa do Shift+clique
  int _loadId = 0; // navegação rápida: a listagem de uma pasta antiga não pode aparecer na nova
  String filter = '';

  /// Quantas vezes cada pasta foi aberta para a frente: faz parte da chave da posição da lista, então
  /// entrar abre no topo e "voltar" devolve onde estava.
  final Map<String, int> visits = {};
  List<FsEntry>? _visOf;
  String _visFilter = '';
  List<FsEntry> _vis = const [];

  static String _placeOf(String path) => AppState.instance.volumeOf(path)?.path ?? path;

  IconData get icon {
    final v = AppState.instance.volumeOf(root);
    if (v == null || v.path != root) return Icons.folder_rounded;
    return volumeIcon(v);
  }

  String get title => AppState.instance.displayName(path);

  /// No topo de um armazenamento: daqui se volta para o Início. Subir mais, só pelo título.
  bool get atTop => AppState.instance.volumeOf(path)?.path == path;
  bool get canGoUp => parentOf(path) != path;

  List<FsEntry> get selectedEntries => entries.where((e) => selected.contains(e.path)).toList();

  List<int> get _selectedIndexes {
    final v = visible;
    return [
      for (var i = 0; i < v.length; i++)
        if (selected.contains(v[i].path)) i,
    ];
  }

  /// Há ao menos dois selecionados com itens não selecionados entre eles.
  bool get canSelectRange {
    final idx = _selectedIndexes;
    return idx.length >= 2 && idx.last - idx.first + 1 > idx.length;
  }

  List<FsEntry> get visible {
    if (filter.isEmpty) return entries;
    // Lido várias vezes por desenho: filtra de novo só quando a lista ou o texto mudam.
    if (!identical(_visOf, entries) || _visFilter != filter) {
      final q = NameQuery(filter);
      _vis = entries.where((e) => q.matches(e.name)).toList();
      _visOf = entries;
      _visFilter = filter;
    }
    return _vis;
  }
}

/// Estado do navegador (várias abas). Único no app para que outras telas possam abrir pastas nele.
class BrowserController extends ChangeNotifier {
  BrowserController._() {
    AppState.instance
      ..addListener(_onAppState)
      ..onPathsMoved = _onPathsMoved;
  }
  static final instance = BrowserController._();

  /// Pasta renomeada ou movida: a janela que está nela (ou dentro dela) segue junto, com o histórico.
  void _onPathsMoved(Map<String, String> moves) {
    for (final t in [...tabs, ?_idle]) {
      final path = movedPath(t.path, moves);
      t.root = movedPath(t.root, moves);
      for (final list in [t.history, t.forward]) {
        for (var i = 0; i < list.length; i++) {
          list[i] = movedPath(list[i], moves);
        }
      }
      if (path == t.path) continue;
      t
        ..path = path
        ..entries = const []
        ..selected.clear();
      if (identical(t, tabs.isEmpty ? _idle : tabs[index]) || identical(t, _side)) unawaited(_load(t));
    }
  }

  /// Abas abertas; pode estar vazia (só o Início).
  final List<BrowserTab> tabs = [];
  BrowserTab? _idle; // o que [tab] devolve sem abas; vira aba de verdade quando Arquivos é aberto
  bool _restored = false;
  int index = 0;
  final Set<TransferTask> _seenFinished = {};
  Settings? _lastSettings;

  BrowserTab get tab {
    _restoreTabs();
    return tabs.isEmpty ? _idle ??= BrowserTab(AppState.instance.startDir) : tabs[index];
  }

  // ---- Dois painéis ----

  /// A janela do outro painel; null = um painel só. A do painel em uso é [tab]: tudo o que age na janela atual age no
  /// lado em que a pessoa tocou por último.
  BrowserTab? get side {
    _restoreTabs();
    return _side;
  }

  BrowserTab? _side;
  bool _sideLeft = false;

  /// (esquerda, direita), ou null com um painel só.
  (BrowserTab, BrowserTab)? get sides => switch (side) {
    null => null,
    final s => _sideLeft ? (s, tab) : (tab, s),
  };

  /// Mostra outra janela ao lado: a vizinha ou, sem nenhuma, uma nova no mesmo armazenamento.
  Future<void> openSide() async {
    ensureTab();
    if (_side != null) return;
    if (tabs.length < 2) {
      final place = AppState.instance.volumeOf(tab.path)?.path ?? tab.path;
      tabs.insert(index + 1, BrowserTab(place, root: place));
    }
    _side = tabs[index + 1 < tabs.length ? index + 1 : index - 1];
    _sideLeft = false;
    notifyListeners();
    await _load(_side!, quiet: true);
  }

  void closeSide() {
    _side = null;
    notifyListeners();
  }

  /// Passa a usar [t], se for a do outro painel. Os lados não trocam de lugar.
  void focus(BrowserTab t) {
    if (!identical(t, _side)) return;
    _side = tab;
    _sideLeft = !_sideLeft;
    index = tabs.indexOf(t);
    notifyListeners();
  }

  void swapSides() {
    _sideLeft = !_sideLeft;
    notifyListeners();
  }

  /// Mostra a janela [i] no painel em uso; se ela já está no outro, passa para lá.
  void _show(int i) => identical(tabs[i], _side) ? focus(tabs[i]) : index = i;

  /// Janelas fechadas: o outro painel não pode ficar com uma que não existe nem com a mesma deste.
  void _keepSides() {
    final s = _side;
    if (s == null || tabs.isNotEmpty && tabs.contains(s) && !identical(s, tabs[index])) return;
    _side = tabs.where((t) => !identical(t, tabs[index])).firstOrNull;
    if (_side case final t?) unawaited(_load(t, quiet: true));
  }

  /// Algo mudou numa janela por fora daqui.
  void changed() => notifyListeners();

  /// Arquivos foi aberto sem nenhuma aba: a pasta inicial ganha a sua.
  void ensureTab() {
    final t = tab;
    if (tabs.isNotEmpty) return;
    tabs.add(t);
    _idle = null;
    index = 0;
    notifyListeners();
  }

  /// Nome na faixa de abas: a pasta em que a janela está. Curto, para caberem várias. Duas pastas diferentes com o
  /// mesmo nome mostram também a de cima: "DCIM/Camera" e "Backup/Camera".
  String labelOf(BrowserTab t) {
    final name = shortVolume(t.title);
    final twin = tabs.any((o) => o.path != t.path && shortVolume(o.title) == name);
    final up = parentOf(t.path);
    return twin && up != t.path ? '${shortVolume(AppState.instance.displayName(up))}/$name' : name;
  }

  /// "Interno" no lugar de "Armazenamento interno", onde o espaço é pouco.
  static String shortVolume(String label) =>
      label == currentL10n.coreVolumeInternal ? currentL10n.browserTabInternal : label;

  /// Toque em um local (armazenamento, pasta do menu): abre outra janela. Se já há uma parada nele, mostra essa,
  /// para não juntar janelas iguais.
  Future<void> openPlace(String place) async {
    _restoreTabs();
    final i = tabs.indexWhere((t) => t.path == place);
    if (i >= 0) return switchTab(i);
    _idle = null;
    tabs.add(BrowserTab(place, root: place));
    index = tabs.length - 1;
    await refresh();
  }

  /// Mostra [path] vindo de outra tela: em uma aba cujo local o contenha (de preferência a atual) ou em uma nova.
  Future<void> reveal(String path) async {
    _restoreTabs();
    if (tabs.isEmpty || !isWithin(tab.root, path)) {
      final i = tabs.indexWhere((t) => isWithin(t.root, path));
      if (i < 0) return open(path, newTab: true);
      _show(i);
    }
    await open(path);
  }

  /// Reabre as janelas da última vez (as que ainda existem).
  void _restoreTabs() {
    if (_restored) return;
    _restored = true;
    final app = AppState.instance;
    final fixed = app.defaultTabs.isNotEmpty;
    for (final (i, p) in (fixed ? app.defaultTabs : app.openTabs).indexed) {
      final root = fixed ? null : app.tabRoots.elementAtOrNull(i);
      if (Directory(p).existsSync()) tabs.add(BrowserTab(p, root: root != null && isWithin(root, p) ? root : null));
    }
    if (tabs.isEmpty) return;
    index = app.activeTab.clamp(0, tabs.length - 1);
    tabs[index].loading = true;
    // Com alguma pasta sumida ou janelas fixas, as posições guardadas já não dizem qual era a do lado.
    if (!fixed && tabs.length == app.openTabs.length && app.sideTab >= 0 && app.sideTab < tabs.length) {
      if (app.sideTab != index) _side = tabs[app.sideTab]..loading = true;
      _sideLeft = app.sideLeft;
    }
  }

  @override
  void notifyListeners() {
    if (_restored) {
      AppState.instance.saveTabs(
        [for (final t in tabs) t.path],
        [for (final t in tabs) t.root],
        index,
        side: _side == null ? -1 : tabs.indexOf(_side!),
        sideLeft: _sideLeft,
      );
    }
    super.notifyListeners();
  }

  void _onAppState() {
    final app = AppState.instance;
    // Copiar/mover terminou: recarrega para mostrar o resultado.
    final newlyDone = app.tasks.where((t) => t.finished && _seenFinished.add(t)).toList();
    final settingsChanged = !identical(_lastSettings, app.settings);
    _lastSettings = app.settings;
    if (newlyDone.isNotEmpty || settingsChanged) refresh();
  }

  Future<void> ensureLoaded() async {
    final todo = [
      for (final t in [tab, ?side])
        if (t.entries.isEmpty && t.error == null) t,
    ];
    for (final t in todo) {
      // Chamado enquanto a tela é montada: ela já lê o "carregando", e avisar agora seria no meio da montagem.
      t.loading = true;
    }
    await Future.wait([for (final t in todo) _load(t, quiet: true)]);
  }

  final _watches = <String, StreamSubscription<FileSystemEvent>>{}; // pasta aberta -> aviso de mudança
  final _watchWaits = <String, Timer>{};

  /// Arquivo chegou, saiu ou mudou na pasta aberta: recarrega sozinho (um download, outro app salvando).
  void _watchFolder(String path) {
    final open = {tab.path, ?_side?.path};
    _watches.removeWhere((p, watch) {
      if (open.contains(p)) return false;
      unawaited(watch.cancel());
      _watchWaits.remove(p)?.cancel();
      return true;
    });
    if (!open.contains(path) || _watches.containsKey(path)) return;
    try {
      _watches[path] = Directory(path).watch().listen((_) {
        // Um download gera vários eventos seguidos: recarrega uma vez só, quando acalmar.
        _watchWaits[path]?.cancel();
        _watchWaits[path] = Timer(const Duration(milliseconds: 500), () {
          for (final t in [tab, ?_side]) {
            if (t.path == path) unawaited(_load(t, quiet: true));
          }
        });
      }, onError: (Object _) {}); // pasta apagada ou sem suporte: segue sem atualizar sozinha
    } on Object {
      // Sistema de arquivos que não avisa mudanças (rede, alguns cartões): o botão Atualizar continua valendo.
    }
  }

  /// [quiet]: recarga automática, sem o indicador de carregando. O outro painel vai junto: copiar, mover ou excluir
  /// num lado muda o que se vê no outro.
  Future<void> refresh({bool quiet = false}) =>
      Future.wait([_load(tab, quiet: quiet), if (side case final s?) _load(s, quiet: true)]);

  Future<void> _load(BrowserTab t, {bool quiet = false}) async {
    final id = ++t._loadId;
    final s = AppState.instance.settings;
    if (!quiet) {
      t.loading = true;
      notifyListeners();
    }
    try {
      final all = await listDirectory(t.path, showHidden: s.showHidden);
      if (id != t._loadId) return;
      // "Ocultar da lista" segue a mesma chave de "Mostrar arquivos ocultos".
      final list = s.showHidden ? all : withoutHiddenPaths(all, AppState.instance.hiddenPaths);
      t.entries = pinnedFirst(sortEntries(list, s.sortBy, descending: s.sortDesc), AppState.instance.pinnedPaths);
      t.error = null;
      _watchFolder(t.path);
      AppState.instance.addRecentDir(t.path);
      if (t.selected.isNotEmpty) t.selected.retainAll({for (final e in t.entries) e.path});
    } on FileSystemException catch (e) {
      if (id != t._loadId) return;
      t.entries = const [];
      t.error = errorReasonOf(e) == ErrorReason.noPermission
          ? currentL10n.browserNoPermission
          : currentL10n.browserCannotOpen(describeError(e));
    }
    t.loading = false;
    notifyListeners();
  }

  /// [keepPlace]: subir para a pasta de cima volta ao ponto em que a lista dela estava.
  Future<void> open(String path, {bool newTab = false, bool keepPlace = false}) async {
    if (newTab) {
      _restoreTabs();
      _idle = null;
      tabs.add(BrowserTab(path));
      index = tabs.length - 1;
    } else if (tab.path != path) {
      tab.history.add(tab.path);
      tab.forward.clear();
      tab
        ..path = path
        ..entries =
            const [] // a lista antiga não pode ficar tocável sob o título novo
        ..filter = ''
        ..selected.clear();
      if (!keepPlace) tab.visits.update(path, (n) => n + 1, ifAbsent: () => 1);
      // Subiu além do local que abriu a aba: ela passa a ser do armazenamento.
      if (!isWithin(tab.root, path)) tab.root = BrowserTab._placeOf(path);
    }
    await _load(tab);
  }

  bool get atTop => tab.atTop;
  bool get canGoUp => tab.canGoUp;

  Future<void> up() async {
    if (canGoUp) await open(parentOf(tab.path), keepPlace: true);
  }

  /// Botão "voltar" do Android: sai da seleção, depois do filtro, depois volta no histórico.
  Future<bool> back() async {
    final t = tab;
    if (t.selected.isNotEmpty) {
      clearSelection();
      return true;
    }
    if (t.filter.isNotEmpty) {
      setFilter('');
      return true;
    }
    if (t.history.isEmpty) return false;
    t.forward.add(t.path);
    t
      ..path = t.history.removeLast()
      ..entries = const [];
    await refresh();
    return true;
  }

  /// Desfaz o último "voltar" no histórico da janela.
  Future<void> goForward() async {
    final t = tab;
    if (t.forward.isEmpty) return;
    t.history.add(t.path);
    t.path = t.forward.removeLast();
    t
      ..entries = const []
      ..filter = ''
      ..selected.clear();
    await refresh();
  }

  void switchTab(int i) {
    if (tabs.isEmpty) return;
    _show(i.clamp(0, tabs.length - 1));
    notifyListeners();
    ensureLoaded();
  }

  /// Fecha todas as janelas menos a atual.
  void closeOthers() {
    if (tabs.isEmpty) return;
    final keep = tab;
    tabs
      ..clear()
      ..add(keep);
    index = 0;
    _side = null;
    notifyListeners();
  }

  void closeTab(int i) {
    tabs.removeAt(i);
    if (index > 0 && (i < index || index >= tabs.length)) index--; // a janela aberta continua a mesma
    _keepSides();
    notifyListeners();
    if (tabs.isNotEmpty) ensureLoaded();
  }

  /// Cartão ou pendrive retirado: as janelas dele não têm mais o que mostrar.
  void closeWithin(String volume) {
    for (var i = tabs.length - 1; i >= 0; i--) {
      if (isWithin(volume, tabs[i].path)) closeTab(i);
    }
  }

  void setFilter(String q) {
    tab.filter = q;
    notifyListeners();
  }

  void toggleSelect(String path) {
    final s = tab.selected;
    s.contains(path) ? s.remove(path) : s.add(path);
    tab.anchor = path;
    notifyListeners();
  }

  /// Seleção arrastando: troca tudo o que está marcado.
  void setSelected(Set<String> paths) {
    tab.selected
      ..clear()
      ..addAll(paths);
    notifyListeners();
  }

  /// Shift+clique: marca do último item tocado até [path] (inclusive) e desmarca o resto, como no Explorador.
  /// Sem ponta válida, só marca [path].
  void selectTo(String path) {
    final t = tab;
    final v = t.visible;
    final to = v.indexWhere((e) => e.path == path);
    if (to < 0) return;
    final from = t.anchor == null ? -1 : v.indexWhere((e) => e.path == t.anchor);
    t.selected.clear();
    if (from < 0) {
      t.selected.add(path);
      t.anchor = path;
    } else {
      final (a, b) = from <= to ? (from, to) : (to, from);
      t.selected.addAll([for (var i = a; i <= b; i++) v[i].path]);
    }
    notifyListeners();
  }

  void selectAll() {
    tab.selected.addAll(tab.visible.map((e) => e.path));
    notifyListeners();
  }

  /// Marca os não selecionados e desmarca os selecionados (só entre os visíveis).
  void invertSelection() {
    final s = tab.selected;
    final visible = tab.visible.map((e) => e.path).toList();
    final next = visible.where((p) => !s.contains(p)).toList();
    s
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  bool get canSelectRange => tab.canSelectRange;

  /// "Selecionar intervalo" do ES: marca tudo entre o primeiro e o último selecionado.
  void selectRange() {
    final idx = tab._selectedIndexes;
    if (idx.length < 2) return;
    final v = tab.visible;
    tab.selected.addAll([for (var i = idx.first; i <= idx.last; i++) v[i].path]);
    notifyListeners();
  }

  void clearSelection() {
    tab.selected.clear();
    notifyListeners();
  }

  List<FsEntry> get selectedEntries => tab.selectedEntries;
}

/// "Fixar no topo": os itens fixados vêm primeiro, na ordem em que já estavam.
List<FsEntry> pinnedFirst(List<FsEntry> entries, List<String> pinned) {
  if (pinned.isEmpty) return entries;
  final set = pinned.toSet();
  return [...entries.where((e) => set.contains(e.path)), ...entries.where((e) => !set.contains(e.path))];
}
