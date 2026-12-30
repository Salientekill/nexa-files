import 'dart:async';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kBackMouseButton, kForwardMouseButton;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/docx.dart';
import '../editors/docx_editor_page.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/saf.dart';
import '../../l10n/l10n.dart';
import '../analysis/items_page.dart';
import '../home/hub_tools.dart' show toolColor;
import '../scan/scan_flow.dart';
import '../settings_page.dart';
import '../shell.dart';
import '../analysis/analysis_page.dart';
import '../floating_nav_bar.dart';
import '../print/print_flow.dart';
import '../tips.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'browser_controller.dart';
import 'browser_keys.dart';
import 'browser_split.dart';
import 'windows_page.dart';
import 'browser_widgets.dart';
import 'details_sheet.dart';
import 'clipboard_sheet.dart';
import 'entry_actions.dart';
import 'saf_access_card.dart';
import '../widgets/drag_select.dart';
import '../analysis/recent_searches.dart';

/// Aba Arquivos: uma janela ou, com largura para isso, duas lado a lado.
class BrowserPage extends StatelessWidget {
  const BrowserPage({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final fits = box.maxWidth >= splitMinWidth, ctrl = BrowserController.instance;
      return ListenableBuilder(
        listenable: ctrl,
        builder: (context, _) => fits && ctrl.side != null
            ? SplitView(
                pane: (t, {required left}) => BrowserPane(key: ValueKey(left), tab: t, canSplit: true),
              )
            : BrowserPane(canSplit: fits),
      );
    },
  );
}

/// Uma janela: barra, trilha, lista e ações.
class BrowserPane extends StatefulWidget {
  const BrowserPane({super.key, this.tab, this.canSplit = false});

  /// A janela mostrada neste lado; null = um painel só, com a janela atual.
  final BrowserTab? tab;
  final bool canSplit;

  @override
  State<BrowserPane> createState() => _BrowserPaneState();
}

class _BrowserPaneState extends State<BrowserPane> {
  final _all = BrowserController.instance;

  /// Para agir: passa a usar este lado antes. O toque já faz isso, mas o leitor de tela aciona sem tocar.
  BrowserController get _ctrl {
    if (widget.tab case final t?) _all.focus(t);
    return _all;
  }

  BrowserTab get _tab => widget.tab ?? _all.tab;
  bool get _split => widget.tab != null;
  bool get _active => identical(_tab, _all.tab);
  final _app = AppState.instance;
  final _search = TextEditingController();
  final _scroll = ScrollController(); // compartilhado com a barra de rolagem arrastável
  bool _searching = false;
  bool _dropping = false; // arquivos do sistema sendo arrastados por cima da lista

  /// Windows/Linux: arrastar do Explorador/gerenciador e botões laterais do mouse. No Android o botão voltar do
  /// mouse já vira o voltar do sistema (cairia duas vezes) e o arrastar vem com content://, não com caminho.
  static final _desktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  // Voltou de outro app (baixou algo no navegador ou no WhatsApp): a pasta aberta mostra o que chegou.
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _all.ensureLoaded();
    _life = AppLifecycleListener(
      onResume: () {
        if (_active) _all.refresh(quiet: true); // recarrega os dois lados
      },
    );
    // No HardwareKeyboard, e não num Focus: funciona sem depender de onde o foco ficou depois de trocar de aba
    // ou fechar um diálogo. [_onKey] confere se o navegador é mesmo o que está na frente.
    // Só no computador: no Android um teclado Bluetooth faria o Delete abrir a exclusão e o Backspace voltar pasta.
    if (_desktop) HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _life.dispose();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _closeSearch() {
    _search.clear();
    _ctrl.setFilter('');
    setState(() => _searching = false);
  }

  Future<void> _goUp() async {
    _ctrl.tab.history.clear(); // subir não deve criar um "voltar" de volta para cá
    await _ctrl.up();
    _ctrl.tab.history.clear();
  }

  Future<void> _onBack() async {
    final shell = Shell.scaffoldKey.currentState;
    if (shell?.isDrawerOpen ?? false) return shell!.closeDrawer();
    if (Nav.instance.value != Nav.files) {
      Nav.instance.value = Nav.home;
      return;
    }
    if (_searching) return _closeSearch();
    if (await _ctrl.back()) return;
    if (_ctrl.canGoUp && !_ctrl.atTop) {
      await _goUp();
    } else {
      Nav.instance.value = Nav.home;
    }
  }

  /// Voltar do teclado e do mouse: como o do Android, mas sem sair para o Início quando não há histórico
  /// (no Explorador, Backspace sem histórico não faz nada).
  void _historyBack() {
    if (_searching) return _closeSearch();
    _ctrl.back();
  }

  bool _dragging = false; // seleção arrastando em andamento

  void _onPointerDown(PointerDownEvent e) {
    if (!_desktop || e.kind != PointerDeviceKind.mouse) return;
    if (e.buttons & kBackMouseButton != 0) {
      _historyBack();
    } else if (e.buttons & kForwardMouseButton != 0) {
      _ctrl.goForward();
    }
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted || !_active) return false;
    // Só com a aba Arquivos na frente, sem diálogo, menu ou tela por cima, e sem o menu lateral aberto.
    if (Nav.instance.value != Nav.files || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    if (Shell.scaffoldKey.currentState?.isDrawerOpen ?? false) return false;
    final hk = HardwareKeyboard.instance;
    final key = browserKeyFor(
      event.logicalKey,
      ctrl: hk.isControlPressed || hk.isMetaPressed,
      shift: hk.isShiftPressed,
      alt: hk.isAltPressed,
    );
    if (key == null) return false;
    if (typingInTextField()) {
      // No campo de busca, as teclas são do texto; Esc fecha a busca.
      if (key == BrowserKey.escape && _searching) {
        _closeSearch();
        return true;
      }
      return false;
    }
    return _runKey(key);
  }

  /// Executa o atalho; false = não se aplica agora (a tecla segue para quem mais a queira).
  bool _runKey(BrowserKey key) {
    final t = _ctrl.tab;
    final sel = _ctrl.selectedEntries;
    switch (key) {
      case BrowserKey.back:
        _historyBack();
      case BrowserKey.forward:
        _ctrl.goForward();
      case BrowserKey.up:
        if (!_ctrl.canGoUp || _ctrl.atTop) return false;
        _goUp();
      case BrowserKey.open:
        if (sel.length != 1) return false;
        _ctrl.clearSelection();
        _activate(sel.single, keyboard: true);
      case BrowserKey.refresh:
        _ctrl.refresh();
      case BrowserKey.selectAll:
        _ctrl.selectAll();
      case BrowserKey.escape:
        if (_searching) {
          _closeSearch();
        } else if (sel.isNotEmpty) {
          _ctrl.clearSelection();
        } else {
          return false;
        }
      case BrowserKey.copy || BrowserKey.cut:
        if (sel.isEmpty) return false;
        _app.setClipboard([for (final e in sel) e.path], cut: key == BrowserKey.cut);
        _ctrl.clearSelection();
      case BrowserKey.paste:
        if (_app.clipboard == null) return false;
        pasteFlow(context, t.path);
      case BrowserKey.delete || BrowserKey.deletePermanently:
        if (sel.isEmpty) return false;
        deleteFlow(context, [for (final e in sel) e.path], permanent: key == BrowserKey.deletePermanently);
      case BrowserKey.rename:
        if (sel.length != 1) return false;
        _ctrl.clearSelection();
        renameFlow(context, sel.single);
      case BrowserKey.search:
        setState(() => _searching = true);
      case BrowserKey.newTab:
        _ctrl.open(t.path, newTab: true);
      case BrowserKey.closeTab:
        if (_ctrl.tabs.isEmpty) return false;
        _ctrl.closeTab(_ctrl.index);
        if (_ctrl.tabs.isEmpty) Nav.instance.value = Nav.home; // como o X da faixa de abas
      case BrowserKey.nextTab || BrowserKey.previousTab:
        final n = _ctrl.tabs.length;
        if (n < 2) return false;
        _ctrl.switchTab((_ctrl.index + (key == BrowserKey.nextTab ? 1 : n - 1)) % n);
      case BrowserKey.otherPane:
        if (!_split) return false;
        _all.focus(_all.side!);
      case BrowserKey.newFolder:
        newFolderFlow(context, t.path);
      case BrowserKey.toggleHidden:
        final s = _app.settings;
        _app.updateSettings(s.copyWith(showHidden: !s.showHidden));
    }
    return true;
  }

  /// Arquivos soltos vindos do sistema: copia para a pasta aberta. Ignora o que já está nela e pastas soltas
  /// dentro delas mesmas.
  void _onDrop(DropDoneDetails details) {
    setState(() => _dropping = false);
    final dir = _tab.path;
    final paths = [
      for (final f in details.files)
        if (f.path.isNotEmpty && parentOf(f.path) != dir && !isWithin(f.path, dir)) f.path,
    ];
    if (paths.isNotEmpty) transferFlow(context, paths, dir, move: false);
  }

  void _activate(FsEntry e, {bool keyboard = false}) {
    final t = _ctrl.tab;
    if (!keyboard) {
      // Clique com teclado físico, como no Explorador: Shift marca o intervalo, Ctrl marca um a um.
      final hk = HardwareKeyboard.instance;
      if (hk.isShiftPressed) return _ctrl.selectTo(e.path);
      if (hk.isControlPressed || hk.isMetaPressed) return _ctrl.toggleSelect(e.path);
    }
    if (t.selected.isNotEmpty) return _ctrl.toggleSelect(e.path);
    if (e.isDir) {
      _ctrl.open(e.path);
    } else {
      openEntry(context, e, siblings: t.visible);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_all, _app, Nav.instance, Shell.drawerOpen]),
      builder: (context, _) {
        final t = _tab;
        final selecting = t.selected.isNotEmpty;
        return PopScope(
          // As abas ficam montadas juntas, e este aviso vale para todas: no Início, sem o menu aberto, o sistema fecha o app.
          canPop: Nav.instance.value == Nav.home && !Shell.drawerOpen.value,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _active) _onBack();
          },
          child: Listener(
            onPointerDown: _onPointerDown,
            child: Scaffold(
              extendBody: true,
              appBar: selecting ? _selectionBar(t) : _mainBar(t),
              body: Column(
                children: [
                  // Altura fixa e igual com arquivos marcados: a lista não pula.
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.4,
                    child: Row(
                      children: [
                        Expanded(
                          child: Breadcrumbs(path: t.path, volumes: _app.volumes, onTap: (p) => _ctrl.open(p)),
                        ),
                        if (!selecting)
                          SortButton(
                            settings: _app.settings,
                            count: t.loading && t.entries.isEmpty ? null : t.visible.length,
                          ),
                      ],
                    ),
                  ),
                  // Barra fina em vez de um círculo no meio: aparece também ao recarregar uma pasta já mostrada.
                  SizedBox(
                    height: 2,
                    child: t.loading
                        ? const _Late(Duration(milliseconds: 250), child: LinearProgressIndicator(minHeight: 2))
                        : null,
                  ),
                  if (_searching && t.filter.isEmpty && _app.recentSearches.isNotEmpty)
                    RecentSearchChips(
                      onPick: (q) {
                        _search.text = q;
                        _ctrl.setFilter(q);
                      },
                    ),
                  // Durante o arrasto ela fica: sumir no meio faria a lista subir debaixo do dedo.
                  if (!selecting && !_searching && !_desktop) const TipCard(Tip.select),
                  if (_app.clipboard != null && (!selecting || _dragging)) PasteBar(targetDir: t.path),
                  Expanded(
                    child: _split
                        ? SplitDropArea(tab: t, child: _desktop ? _dropTarget(t) : _content(t))
                        : (_desktop ? _dropTarget(t) : _content(t)),
                  ),
                ],
              ),
              floatingActionButton: selecting || _searching || _app.tasks.isNotEmpty || !_active
                  ? null
                  : FloatingActionButton(
                      tooltip: context.l10n.browserCreate,
                      onPressed: () => _createMenu(t.path),
                      child: const LineIcon(Icons.add_rounded),
                    ),
              // Com dois painéis, a barra de ações é uma só, por cima dos dois.
              bottomNavigationBar: selecting && !_split ? SelectionActions(controller: _all) : null,
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _mainBar(BrowserTab t) {
    if (_searching) {
      return AppBar(
        leading: IconButton(
          tooltip: context.l10n.browserCloseSearch,
          icon: const LineIcon(Icons.arrow_back_rounded),
          onPressed: _closeSearch,
        ),
        title: TextField(
          controller: _search,
          autofocus: true,
          decoration: InputDecoration(
            hintText: context.l10n.browserFilterHint,
            filled: false,
            border: InputBorder.none,
          ),
          onChanged: (q) => _ctrl.setFilter(q),
          textInputAction: TextInputAction.search,
          onSubmitted: (q) => _deepSearch(t.path, q),
        ),
        actions: [
          IconButton(
            tooltip: context.l10n.browserSearchSubfolders,
            icon: const LineIcon(Icons.manage_search_rounded),
            onPressed: () => _deepSearch(t.path, _search.text),
          ),
          IconButton(
            tooltip: context.l10n.browserSearchContent,
            icon: const LineIcon(Icons.find_in_page_rounded),
            onPressed: () => _deepSearch(t.path, _search.text, content: true),
          ),
        ],
      );
    }
    final s = _app.settings;
    return AppBar(
      toolbarHeight: 48,
      leadingWidth: 48,
      titleSpacing: 0,
      // Sobe uma pasta; no topo do volume, volta ao Início.
      leading: IconButton(
        tooltip: t.atTop ? context.l10n.uiTabHome : context.l10n.browserUpFolder,
        icon: const LineIcon(Icons.arrow_back_rounded, size: 22),
        onPressed: () => _ctrl.canGoUp && !_ctrl.atTop ? _goUp() : Nav.instance.value = Nav.home,
      ),
      title: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _pickAncestor(t.path),
        child: Text(BrowserController.shortVolume(t.title), maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      actions: [
        if (widget.canSplit && _active)
          IconButton(
            tooltip: _split ? context.l10n.splitClose : context.l10n.splitOpen,
            isSelected: _split,
            icon: LineIcon(
              Icons.splitscreen_rounded,
              size: 22,
              color: _split ? Theme.of(context).colorScheme.primary : null,
            ),
            onPressed: () => _split ? _all.closeSide() : _all.openSide(),
          ),
        IconButton(
          tooltip: context.l10n.browserSearch,
          icon: const LineIcon(Icons.search_rounded, size: 22),
          onPressed: () => setState(() => _searching = true),
        ),
        PopupMenuButton<String>(
          tooltip: context.l10n.browserMoreOptions,
          onSelected: (v) => _menu(v, t),
          itemBuilder: (_) => [
            if (t.history.isNotEmpty) PopupMenuItem(value: 'back', child: Text(context.l10n.back)),
            if (t.forward.isNotEmpty) PopupMenuItem(value: 'forward', child: Text(context.l10n.browserForward)),
            PopupMenuItem(value: 'recent', child: Text(context.l10n.browserRecentFolders)),
            PopupMenuItem(value: 'view', child: Text(context.l10n.browserViewMode)),
            PopupMenuItem(value: 'tab', child: Text(context.l10n.browserNewWindow)),
            PopupMenuItem(value: 'windows', child: Text(context.l10n.browserWindowsCount(_all.tabs.length))),
            PopupMenuItem(
              value: 'bookmark',
              child: Text(
                _app.isBookmarked(t.path) ? context.l10n.browserRemoveBookmark : context.l10n.browserAddBookmark,
              ),
            ),
            CheckedPopupMenuItem(value: 'hidden', checked: s.showHidden, child: Text(context.l10n.browserShowHidden)),
            if (_app.clipHistory.isNotEmpty)
              PopupMenuItem(value: 'clipboard', child: Text(context.l10n.browserClipboard)),
            PopupMenuItem(value: 'all', child: Text(context.l10n.browserSelectAll)),
            PopupMenuItem(value: 'refresh', child: Text(context.l10n.refresh)),
            if (_app.volumeOf(t.path) != null)
              PopupMenuItem(value: 'analysis', child: Text(context.l10n.browserFullStorageAnalysis)),
            if (_desktop) PopupMenuItem(value: 'keys', child: Text(context.l10n.browserKeyboardShortcuts)),
            PopupMenuItem(value: 'settings', child: Text(context.l10n.settings)),
          ],
        ),
      ],
    );
  }

  static IconData _viewIcon(ViewMode v) => switch (v) {
    ViewMode.list => Icons.view_list_rounded,
    ViewMode.compact => Icons.view_headline_rounded,
    ViewMode.grid => Icons.grid_view_rounded,
    ViewMode.gallery => Icons.view_module_rounded,
  };

  Future<void> _pickView() async {
    final now = _app.settings.viewMode;
    final picked = await showModalBottomSheet<ViewMode>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final v in ViewMode.values)
              ListTile(
                leading: LineIcon(_viewIcon(v)),
                title: Text(v.label),
                selected: v == now,
                trailing: v == now ? const LineIcon(Icons.check_rounded, size: 20) : null,
                onTap: () => Navigator.pop(ctx, v),
              ),
          ],
        ),
      ),
    );
    if (picked != null) _app.updateSettings(_app.settings.copyWith(viewMode: picked));
  }

  PreferredSizeWidget _selectionBar(BrowserTab t) => AppBar(
    toolbarHeight: 48,
    leadingWidth: 48,
    titleSpacing: 0,
    leading: IconButton(
      tooltip: context.l10n.browserClearSelection,
      icon: const LineIcon(Icons.close_rounded, size: 22),
      onPressed: () => _ctrl.clearSelection(),
    ),
    title: SelectionTitle(entries: t.selectedEntries),
    actions: [
      IconButton(
        tooltip: context.l10n.browserSelectAll,
        icon: LineIcon(Icons.select_all_rounded, size: 22, color: Theme.of(context).colorScheme.primary),
        onPressed: () => _ctrl.selectAll(),
      ),
      PopupMenuButton<VoidCallback>(
        tooltip: context.l10n.browserMoreOptions,
        onSelected: (run) => run(),
        itemBuilder: (_) => [
          PopupMenuItem(value: () => _ctrl.invertSelection(), child: Text(context.l10n.browserInvertSelection)),
          if (t.canSelectRange)
            PopupMenuItem(value: () => _ctrl.selectRange(), child: Text(context.l10n.browserSelectRange)),
          PopupMenuItem(
            value: () {
              final sel = t.selectedEntries;
              sel.length == 1 ? showDetails(context, sel.single) : showMultiDetails(context, sel);
            },
            child: Text(context.l10n.details),
          ),
          if (t.selectedEntries.every((e) => !e.isDir) && printable([for (final e in t.selectedEntries) e.path]))
            PopupMenuItem(
              value: () => printFlow(context, [for (final e in t.selectedEntries) e.path]),
              child: Text(context.l10n.printTitle),
            ),
        ],
      ),
    ],
  );

  void _menu(String v, BrowserTab t) {
    final s = _app.settings;
    switch (v) {
      case 'back':
        _ctrl.back();
      case 'forward':
        _ctrl.goForward();
      case 'recent':
        _recentDirs();
      case 'view':
        _pickView();
      case 'analysis':
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => AnalysisPage(root: _app.volumeOf(t.path)!.path)));
      case 'tab':
        _ctrl.open(t.path, newTab: true);
      case 'windows':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WindowsPage()));
      case 'bookmark':
        _app.toggleBookmark(t.path);
      case 'hidden':
        _app.updateSettings(s.copyWith(showHidden: !s.showHidden));
      case 'clipboard':
        showClipboardSheet(context, t.path);
      case 'all':
        _ctrl.selectAll();
      case 'refresh':
        _ctrl.refresh();
      case 'keys':
        _showShortcuts();
      case 'settings':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
    }
  }

  /// Como o ZArchiver: escolhe qualquer pasta acima da atual, até a raiz do sistema
  /// (ex.: /storage/emulated para ver o 0 e o 999 dos apps duplicados da Xiaomi).
  Future<void> _pickAncestor(String path) async {
    final chain = <String>[path];
    while (parentOf(chain.last) != chain.last) {
      chain.add(parentOf(chain.last));
    }
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final (i, p) in chain.reversed.indexed)
              ListTile(
                contentPadding: EdgeInsets.only(left: 16.0 + i * 12, right: 16),
                leading: FileIcon(path: p, isDir: true, size: 32),
                title: Text(_app.displayName(p)),
                subtitle: Text(p, maxLines: 1, overflow: TextOverflow.ellipsis),
                selected: p == path,
                onTap: () => Navigator.pop(ctx, p),
              ),
          ],
        ),
      ),
    );
    if (picked != null && picked != path) _ctrl.open(picked);
  }

  /// Histórico de pastas visitadas (como o "Histórico" do ES), com Limpar.
  Future<void> _recentDirs() async {
    final dirs = _app.recentDirs.where((p) => p != _ctrl.tab.path).toList();
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SectionHeader(
                context.l10n.browserRecentFolders,
                trailing: dirs.isEmpty
                    ? null
                    : TextButton(
                        onPressed: () {
                          _app.clearRecentDirs();
                          Navigator.pop(ctx);
                        },
                        child: Text(context.l10n.clear),
                      ),
              ),
              if (dirs.isEmpty)
                Padding(padding: const EdgeInsets.all(24), child: Text(context.l10n.browserNoRecentFolders))
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final p in dirs)
                        ListTile(
                          leading: FileIcon(path: p, isDir: true, size: 36),
                          title: Text(_app.displayName(p), maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(_app.friendlyPath(p), maxLines: 1, overflow: TextOverflow.ellipsis),
                          onTap: () => Navigator.pop(ctx, p),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) _ctrl.open(picked);
  }

  void _deepSearch(String dir, String query, {bool content = false}) {
    final q = query.trim();
    if (q.isEmpty && content) return;
    _app.addSearch(q);
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => content ? ItemsPage.content(dir, q) : ItemsPage.search(dir, q)));
  }

  Future<void> _createMenu(String dir) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  context.l10n.browserCreateIn(_app.displayName(dir)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            ListTile(
              leading: IconBadge(Icons.document_scanner_rounded, toolColor('docscan'), size: 40),
              title: Text(context.l10n.scanDocument),
              subtitle: Text(context.l10n.scanDocumentHint),
              onTap: () {
                Navigator.pop(ctx);
                scanFlow(context, dir: safDocId(dir) == null ? dir : null);
              },
            ),
            ListTile(
              leading: const IconBadge(Icons.create_new_folder_rounded, Color(0xFF1E4F8A), size: 40),
              title: Text(context.l10n.browserNewFolder),
              onTap: () {
                Navigator.pop(ctx);
                newFolderFlow(context, dir);
              },
            ),
            ListTile(
              leading: IconBadge(Icons.note_add_rounded, FileKind.code.accent, size: 40),
              title: Text(context.l10n.browserNewTextFile),
              onTap: () {
                Navigator.pop(ctx);
                newFileFlow(context, dir);
              },
            ),
            ListTile(
              leading: IconBadge(Icons.description_rounded, FileKind.document.accent, size: 40),
              title: Text(context.l10n.browserNewWordDoc),
              onTap: () async {
                final nav = Navigator.of(context);
                Navigator.pop(ctx);
                final name = await promptText(
                  context,
                  context.l10n.browserNewDocument,
                  initial: context.l10n.browserNewDocumentFileName,
                  validate: validateName,
                );
                if (name == null || !context.mounted) return;
                final path = await uniquePath(dir, name.toLowerCase().endsWith('.docx') ? name : '$name.docx');
                await File(path).writeAsBytes(writeDocx(const DocxDocument([])));
                BrowserController.instance.refresh();
                await nav.push(MaterialPageRoute<void>(builder: (_) => DocxEditorPage(path: path)));
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _dropTarget(BrowserTab t) {
    final scheme = Theme.of(context).colorScheme;
    return DropTarget(
      onDragEntered: (_) => setState(() => _dropping = true),
      onDragExited: (_) => setState(() => _dropping = false),
      onDragDone: _onDrop,
      child: Stack(
        children: [
          Positioned.fill(child: _content(t)),
          if (_dropping)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: .35),
                    border: Border.all(color: scheme.primary, width: 2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Chip(
                      avatar: const LineIcon(Icons.file_download_rounded),
                      label: Text(context.l10n.browserDropHere),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Lista dos atalhos (Windows/Linux): sem ela ninguém descobre que existem.
  void _showShortcuts() {
    final l = context.l10n;
    final rows = <(String, String)>[
      ('Enter', l.browserKeyOpenSelected),
      ('Backspace · Alt+←', l.back),
      ('Alt+→', l.browserForward),
      ('Alt+↑', l.browserGoToParent),
      ('Ctrl+C · Ctrl+X · Ctrl+V', '${l.copy} · ${l.browserCut} · ${l.browserPasteHere}'),
      ('Ctrl+A', l.browserSelectAll),
      ('Esc', l.browserKeyClearSelection),
      ('Delete', l.delete),
      ('Shift+Delete', l.browserKeyDeleteForever),
      ('F2', l.rename),
      ('F5 · Ctrl+R', l.refresh),
      ('Ctrl+F', l.browserSearch),
      ('Ctrl+Shift+N', l.browserNewFolder),
      ('Ctrl+H', l.browserShowHidden),
      ('Ctrl+T · Ctrl+W', '${l.browserNewWindow} · ${l.browserCloseWindow}'),
      ('Ctrl+Tab · Ctrl+Shift+Tab', l.browserKeySwitchWindow),
      ('F6', l.splitKeyOther),
    ];
    final mono = Theme.of(context).textTheme.labelLarge?.copyWith(fontFamily: 'monospace');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.browserKeyboardShortcuts),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (keys, what) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 190, child: Text(keys, style: mono)),
                      Expanded(child: Text(what)),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Text(l.browserKeyClickSelect),
              const SizedBox(height: 4),
              Text(l.browserKeyMouseButtons),
              const SizedBox(height: 4),
              Text(l.browserKeyDrop),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close))],
      ),
    );
  }

  Widget _content(BrowserTab t) {
    // Android/data|obb sem permissão: o aviso fica acima da lista (ou no lugar dela). A pasta do Nexa abre direto.
    final lock = !t.loading && safLocked(t.path) && (isSafRoot(t.path) || t.error != null || t.entries.isEmpty);
    if (!lock) return _list(t);
    final card = SafAccessCard(path: t.path, onGranted: () => _ctrl.refresh());
    if (t.error != null || t.entries.isEmpty) return ListView(children: [card]);
    return Column(
      children: [
        card,
        Expanded(child: _list(t)),
      ],
    );
  }

  Widget _list(BrowserTab t) {
    if (t.loading && t.entries.isEmpty) {
      return _Late(
        key: ValueKey(t.path),
        const Duration(seconds: 1),
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(
              context.l10n.browserSlowFolder,
              style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      );
    }
    if (t.error != null) {
      return EmptyState(
        icon: Icons.lock_rounded,
        title: t.error!,
        action: FilledButton.tonal(onPressed: _goUp, child: Text(context.l10n.browserGoToParent)),
      );
    }
    final items = t.visible;
    if (items.isEmpty) {
      return EmptyState(
        icon: t.filter.isEmpty ? Icons.folder_open_rounded : Icons.search_off_rounded,
        title: t.filter.isEmpty ? context.l10n.browserEmptyFolder : context.l10n.browserNothingFound,
        action: t.filter.isEmpty
            ? null
            : FilledButton.tonal(
                onPressed: () => _deepSearch(t.path, t.filter),
                child: Text(context.l10n.browserSearchSubfolders),
              ),
      );
    }
    final mode = _app.settings.viewMode;
    final grid = mode.isGrid;
    final big = mode == ViewMode.gallery;
    final compact = mode == ViewMode.compact;
    // Linhas de altura fixa: com letra grande, crescem junto para o texto não ser cortado.
    final grow = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0) - 1;
    // Com a seleção, a barra de ações toma o lugar da barra do app: o fim da lista continua onde estava.
    final end = pageEnd(context, extra: 96 + (t.selected.isEmpty || _split ? 0 : FloatingBar.extentOf(context)));
    // Uma posição guardada por pasta (e por visita): entrar abre no topo, voltar e subir devolvem onde estava.
    final place = PageStorageKey('${identityHashCode(t)}|${t.path}|${t.visits[t.path] ?? 0}|$mode');
    final list = RefreshIndicator(
      onRefresh: () => _ctrl.refresh(),
      // Polegar arrastável para pastas longas (como o "scroll thumb" do ES).
      child: Scrollbar(
        controller: _scroll,
        interactive: true,
        child: grid
            ? GridView.builder(
                key: place,
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(12, 4, 12, end),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: big ? 200 : 128,
                  mainAxisExtent: (big ? 214 : 142) + grow * 50,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: items.length,
                itemBuilder: (_, j) {
                  final e = items[j];
                  return DragSelectItem(
                    index: j,
                    builder: (context, hold) => _carried(
                      t,
                      e,
                      EntryGridTile(
                        entry: e,
                        selected: t.selected.contains(e.path),
                        onTap: () => _activate(e),
                        onLongPress: () => _hold(e, hold),
                        onMenu: () => _entryMenu(e),
                      ),
                    ),
                  );
                },
              )
            : ListView.builder(
                key: place,
                controller: _scroll,
                padding: EdgeInsets.only(bottom: end),
                itemCount: items.length,
                itemExtent: compact ? 44 + grow * 22 : 56 + grow * 38,
                itemBuilder: (_, j) {
                  final e = items[j];
                  return DragSelectItem(
                    index: j,
                    builder: (context, hold) => _carried(
                      t,
                      e,
                      EntryListTile(
                        entry: e,
                        compact: compact,
                        selected: t.selected.contains(e.path),
                        selecting: t.selected.isNotEmpty,
                        onTap: () => _activate(e),
                        onLongPress: () => _hold(e, hold),
                        onMenu: () => _entryMenu(e),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
    return DragSelect<String>(
      selected: t.selected,
      keyAt: (i) => i < items.length ? items[i].path : null,
      onChanged: (s) => _ctrl.setSelected(s),
      onDragging: (on) => setState(() => _dragging = on),
      bottomInset: MediaQuery.paddingOf(context).bottom + FloatingBar.extentOf(context),
      child: list,
    );
  }

  void _entryMenu(FsEntry e) {
    _ctrl; // o menu age na janela em uso
    showEntryMenu(context, e);
  }

  /// Com dois painéis, o que está marcado pode ser levado para o outro lado.
  Widget _carried(BrowserTab t, FsEntry e, Widget tile) =>
      _split && t.selected.contains(e.path) ? SplitDraggable(tab: t, mouse: _desktop, child: tile) : tile;

  /// Segurar um item: marca, e deslizar sem soltar marca os vizinhos.
  void _hold(FsEntry e, VoidCallback start) {
    _ctrl.tab.anchor = e.path;
    start();
  }
}

/// Mostra [child] só se a espera passar de [after]: pasta que abre na hora não pisca aviso nenhum.
class _Late extends StatefulWidget {
  const _Late(this.after, {super.key, required this.child});
  final Duration after;
  final Widget child;

  @override
  State<_Late> createState() => _LateState();
}

class _LateState extends State<_Late> {
  Timer? _timer;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.after, () => setState(() => _show = true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _show ? widget.child : const SizedBox.shrink();
}
