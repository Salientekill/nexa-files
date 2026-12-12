import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../core/transfer.dart';

class BrowserTab {
  BrowserTab(this.path);

  String path;
  final List<String> history = [];
  List<FsEntry> entries = const [];
  bool loading = false;
  String? error;
  final Set<String> selected = {};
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
    if (tabs.isEmpty) tabs.add(BrowserTab(AppState.instance.home)..loading = true);
    return tabs[index];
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
    final s = AppState.instance.settings;
    t.loading = true;
    notifyListeners();
    try {
      final list = await listDirectory(t.path, showHidden: s.showHidden);
      t.entries = sortEntries(list, s.sortBy, descending: s.sortDesc);
      t.error = null;
      t.selected.removeWhere((p) => !t.entries.any((e) => e.path == p));
    } on FileSystemException catch (e) {
      t.entries = const [];
      t.error = e.osError?.errorCode == 13 || e.osError?.errorCode == 5
          ? 'Sem permissão para abrir esta pasta.'
          : 'Não foi possível abrir: ${e.message}';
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
    t.path = t.history.removeLast();
    await refresh();
    return true;
  }

  void switchTab(int i) {
    index = i.clamp(0, tabs.length - 1);
    notifyListeners();
    ensureLoaded();
  }

  void closeTab(int i) {
    if (tabs.length <= 1) return;
    tabs.removeAt(i);
    if (index >= tabs.length) index = tabs.length - 1;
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

  void clearSelection() {
    tab.selected.clear();
    notifyListeners();
  }

  List<FsEntry> get selectedEntries => tab.entries.where((e) => tab.selected.contains(e.path)).toList();
}
