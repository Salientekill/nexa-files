import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../core/transfer.dart';
import '../../l10n/l10n.dart';

class BrowserTab {
  BrowserTab(this.path);

  String path;
  final List<String> history = [];
  final List<String> forward = []; // "Avançar": pastas de onde se voltou
  List<FsEntry> entries = const [];
  bool loading = false;
  String? error;
  final Set<String> selected = {};
  int _loadId = 0; // navegação rápida: a listagem de uma pasta antiga não pode aparecer na nova
  String filter = '';

  String get title => AppState.instance.displayName(path);

  List<FsEntry> get visible {
    if (filter.isEmpty) return entries;
    final q = filter.toLowerCase();
    return entries.where((e) => e.name.toLowerCase().contains(q)).toList();
  }
}

/// Estado do navegador (várias abas). Único no app para que outras telas possam abrir pastas nele.
class BrowserController extends ChangeNotifier {
  BrowserController._() {
    AppState.instance.addListener(_onAppState);
  }
  static final instance = BrowserController._();

  final List<BrowserTab> tabs = [];
  int index = 0;
  final Set<TransferTask> _seenFinished = {};
  Settings? _lastSettings;

  BrowserTab get tab {
    if (tabs.isEmpty) _restoreTabs();
    return tabs[index];
  }

  /// Reabre as janelas da última vez (as que ainda existem); senão, a pasta inicial.
  void _restoreTabs() {
    final app = AppState.instance;
    for (final p in app.defaultTabs.isNotEmpty ? app.defaultTabs : app.openTabs) {
      if (Directory(p).existsSync()) tabs.add(BrowserTab(p));
    }
    if (tabs.isEmpty) tabs.add(BrowserTab(app.startDir));
    index = app.activeTab.clamp(0, tabs.length - 1);
    tabs[index].loading = true;
  }

  @override
  void notifyListeners() {
    if (tabs.isNotEmpty) AppState.instance.saveTabs([for (final t in tabs) t.path], index);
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
    if (tab.entries.isEmpty && tab.error == null) await refresh();
  }

  Future<void> refresh() async {
    final t = tab;
    final id = ++t._loadId;
    final s = AppState.instance.settings;
    t.loading = true;
    notifyListeners();
    try {
      final all = await listDirectory(t.path, showHidden: s.showHidden);
      if (id != t._loadId) return;
      // "Ocultar da lista" segue a mesma chave de "Mostrar arquivos ocultos".
      final list = s.showHidden ? all : withoutHiddenPaths(all, AppState.instance.hiddenPaths);
      t.entries = pinnedFirst(sortEntries(list, s.sortBy, descending: s.sortDesc), AppState.instance.pinnedPaths);
      t.error = null;
      AppState.instance.addRecentDir(t.path);
      if (t.selected.isNotEmpty) t.selected.retainAll({for (final e in t.entries) e.path});
    } on FileSystemException catch (e) {
      if (id != t._loadId) return;
      t.entries = const [];
      t.error = e.osError?.errorCode == 13 || e.osError?.errorCode == 5
          ? currentL10n.browserNoPermission
          : currentL10n.browserCannotOpen(e.message);
    }
    t.loading = false;
    notifyListeners();
  }

  Future<void> open(String path, {bool newTab = false}) async {
    if (newTab) {
      tabs.add(BrowserTab(path));
      index = tabs.length - 1;
    } else if (tab.path != path) {
      tab.history.add(tab.path);
      tab.forward.clear();
      tab
        ..path = path
        ..filter = ''
        ..selected.clear();
    }
    await refresh();
  }

  bool get canGoUp => parentOf(tab.path) != tab.path;

  Future<void> up() async {
    if (canGoUp) await open(parentOf(tab.path));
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
    t.path = t.history.removeLast();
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
      ..filter = ''
      ..selected.clear();
    await refresh();
  }

  void switchTab(int i) {
    index = i.clamp(0, tabs.length - 1);
    notifyListeners();
    ensureLoaded();
  }

  /// Fecha todas as janelas menos a atual.
  void closeOthers() {
    final keep = tab;
    tabs
      ..clear()
      ..add(keep);
    index = 0;
    notifyListeners();
  }

  void closeTab(int i) {
    if (tabs.length <= 1) return;
    tabs.removeAt(i);
    if (i < index || index >= tabs.length) index--; // a janela aberta continua a mesma
    notifyListeners();
  }

  void setFilter(String q) {
    tab.filter = q;
    notifyListeners();
  }

  void toggleSelect(String path) {
    final s = tab.selected;
    s.contains(path) ? s.remove(path) : s.add(path);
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

  /// Há ao menos dois selecionados com itens não selecionados entre eles.
  bool get canSelectRange {
    final idx = _selectedIndexes;
    return idx.length >= 2 && idx.last - idx.first + 1 > idx.length;
  }

  List<int> get _selectedIndexes {
    final v = tab.visible;
    return [
      for (var i = 0; i < v.length; i++)
        if (tab.selected.contains(v[i].path)) i,
    ];
  }

  /// "Selecionar intervalo" do ES: marca tudo entre o primeiro e o último selecionado.
  void selectRange() {
    final idx = _selectedIndexes;
    if (idx.length < 2) return;
    final v = tab.visible;
    tab.selected.addAll([for (var i = idx.first; i <= idx.last; i++) v[i].path]);
    notifyListeners();
  }

  void clearSelection() {
    tab.selected.clear();
    notifyListeners();
  }

  List<FsEntry> get selectedEntries => tab.entries.where((e) => tab.selected.contains(e.path)).toList();
}

/// "Fixar no topo": os itens fixados vêm primeiro, na ordem em que já estavam.
List<FsEntry> pinnedFirst(List<FsEntry> entries, List<String> pinned) {
  if (pinned.isEmpty) return entries;
  final set = pinned.toSet();
  return [...entries.where((e) => set.contains(e.path)), ...entries.where((e) => !set.contains(e.path))];
}
