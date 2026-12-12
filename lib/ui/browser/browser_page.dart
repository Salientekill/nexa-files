import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/docx.dart';
import '../editors/docx_editor_page.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../analysis/items_page.dart';
import '../settings_page.dart';
import '../shell.dart';
import '../widgets/common.dart';
import 'browser_controller.dart';
import 'browser_widgets.dart';
import 'entry_actions.dart';

class BrowserPage extends StatefulWidget {
  const BrowserPage({super.key});

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> {
  final _ctrl = BrowserController.instance;
  final _app = AppState.instance;
  final _search = TextEditingController();
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _ctrl.ensureLoaded();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _closeSearch() {
    _search.clear();
    _ctrl.setFilter('');
    setState(() => _searching = false);
  }

  Future<void> _onBack() async {
    if (_searching) return _closeSearch();
    if (await _ctrl.back()) return;
    if (_ctrl.canGoUp) {
      _ctrl.tab.history.clear(); // subir não deve criar um "voltar" de volta para cá
      await _ctrl.up();
      _ctrl.tab.history.clear();
    } else {
      Nav.instance.value = Nav.home;
    }
  }

  void _activate(FsEntry e) {
    final t = _ctrl.tab;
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
      listenable: Listenable.merge([_ctrl, _app]),
      builder: (context, _) {
        final t = _ctrl.tab;
        final selecting = t.selected.isNotEmpty;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _onBack();
          },
          child: Scaffold(
            appBar: selecting ? _selectionBar(t) : _mainBar(t),
            body: Column(
              children: [
                if (_ctrl.tabs.length > 1) TabStrip(controller: _ctrl),
                Breadcrumbs(path: t.path, volumes: _app.volumes, onTap: _ctrl.open),
                if (_app.clipboard != null && !selecting) PasteBar(targetDir: t.path),
                Expanded(child: _content(t)),
              ],
            ),
            floatingActionButton: selecting || _app.tasks.isNotEmpty
                ? null
                : FloatingActionButton(
                    tooltip: 'Criar',
                    onPressed: () => _createMenu(t.path),
                    child: const Icon(Icons.add_rounded),
                  ),
            bottomNavigationBar: selecting ? SelectionActions(controller: _ctrl) : null,
          ),
        );
      },
    );
  }

  PreferredSizeWidget _mainBar(BrowserTab t) {
    if (_searching) {
      return AppBar(
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: _closeSearch),
        title: TextField(
          controller: _search,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Filtrar nesta pasta…', filled: false, border: InputBorder.none),
          onChanged: _ctrl.setFilter,
          textInputAction: TextInputAction.search,
          onSubmitted: (q) => _deepSearch(t.path, q),
        ),
        actions: [
          IconButton(
            tooltip: 'Buscar o nome nas subpastas',
            icon: const Icon(Icons.manage_search_rounded),
            onPressed: () => _deepSearch(t.path, _search.text),
          ),
          IconButton(
            tooltip: 'Buscar dentro dos arquivos de texto',
            icon: const Icon(Icons.find_in_page_rounded),
            onPressed: () => _deepSearch(t.path, _search.text, content: true),
          ),
        ],
      );
    }
    final s = _app.settings;
    return AppBar(
      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [
        IconButton(
          tooltip: 'Buscar',
          icon: const Icon(Icons.search_rounded),
          onPressed: () => setState(() => _searching = true),
        ),
        IconButton(
          tooltip: s.viewMode == ViewMode.list ? 'Ver em grade' : 'Ver em lista',
          icon: Icon(s.viewMode == ViewMode.list ? Icons.grid_view_rounded : Icons.view_list_rounded),
          onPressed: () =>
              _app.updateSettings(s.copyWith(viewMode: s.viewMode == ViewMode.list ? ViewMode.grid : ViewMode.list)),
        ),
        SortButton(settings: s),
        PopupMenuButton<String>(
          tooltip: 'Mais opções',
          onSelected: (v) => _menu(v, t),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'tab', child: Text('Nova aba')),
            PopupMenuItem(
              value: 'bookmark',
              child: Text(_app.isBookmarked(t.path) ? 'Remover dos favoritos' : 'Adicionar aos favoritos'),
            ),
            CheckedPopupMenuItem(value: 'hidden', checked: s.showHidden, child: const Text('Mostrar ocultos')),
            const PopupMenuItem(value: 'all', child: Text('Selecionar tudo')),
            const PopupMenuItem(value: 'refresh', child: Text('Atualizar')),
            const PopupMenuItem(value: 'settings', child: Text('Configurações')),
          ],
        ),
      ],
    );
  }

  PreferredSizeWidget _selectionBar(BrowserTab t) => AppBar(
    backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
    leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: _ctrl.clearSelection),
    title: Text('${formatCount(t.selected.length)} selecionado(s)'),
    actions: [
      IconButton(tooltip: 'Selecionar tudo', icon: const Icon(Icons.select_all_rounded), onPressed: _ctrl.selectAll),
    ],
  );

  void _menu(String v, BrowserTab t) {
    final s = _app.settings;
    switch (v) {
      case 'tab':
        _ctrl.open(t.path, newTab: true);
      case 'bookmark':
        _app.toggleBookmark(t.path);
      case 'hidden':
        _app.updateSettings(s.copyWith(showHidden: !s.showHidden));
      case 'all':
        _ctrl.selectAll();
      case 'refresh':
        _ctrl.refresh();
      case 'settings':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
    }
  }

  void _deepSearch(String dir, String query, {bool content = false}) {
    final q = query.trim();
    if (q.isEmpty) return;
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
            ListTile(
              leading: const Icon(Icons.create_new_folder_rounded),
              title: const Text('Nova pasta'),
              onTap: () {
                Navigator.pop(ctx);
                newFolderFlow(context, dir);
              },
            ),
            ListTile(
              leading: const Icon(Icons.note_add_rounded),
              title: const Text('Novo arquivo de texto'),
              onTap: () {
                Navigator.pop(ctx);
                newFileFlow(context, dir);
              },
            ),
            ListTile(
              leading: const Icon(Icons.description_rounded),
              title: const Text('Novo documento do Word (.docx)'),
              onTap: () async {
                final nav = Navigator.of(context);
                Navigator.pop(ctx);
                final name = await promptText(
                  context,
                  'Novo documento',
                  initial: 'Documento.docx',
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

  Widget _content(BrowserTab t) {
    if (t.loading && t.entries.isEmpty) return const Center(child: CircularProgressIndicator());
    if (t.error != null) {
      return EmptyState(
        icon: Icons.lock_rounded,
        title: t.error!,
        action: FilledButton.tonal(onPressed: _ctrl.up, child: const Text('Voltar para a pasta acima')),
      );
    }
    final items = t.visible;
    if (items.isEmpty) {
      return EmptyState(
        icon: t.filter.isEmpty ? Icons.folder_open_rounded : Icons.search_off_rounded,
        title: t.filter.isEmpty ? 'Pasta vazia' : 'Nada encontrado nesta pasta',
        message: t.filter.isEmpty ? null : 'Toque em 🔍 para buscar também nas subpastas.',
      );
    }
    final grid = _app.settings.viewMode == ViewMode.grid;
    return RefreshIndicator(
      onRefresh: _ctrl.refresh,
      child: grid
          ? GridView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 120),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 128,
                mainAxisExtent: 142,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: items.length,
              itemBuilder: (_, i) => EntryGridTile(
                entry: items[i],
                selected: t.selected.contains(items[i].path),
                onTap: () => _activate(items[i]),
                onLongPress: () => _ctrl.toggleSelect(items[i].path),
                onMenu: () => showEntryMenu(context, items[i]),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 120),
              itemCount: items.length,
              itemExtent: 68,
              itemBuilder: (_, i) => EntryListTile(
                entry: items[i],
                selected: t.selected.contains(items[i].path),
                selecting: t.selected.isNotEmpty,
                onTap: () => _activate(items[i]),
                onLongPress: () => _ctrl.toggleSelect(items[i].path),
                onMenu: () => showEntryMenu(context, items[i]),
              ),
            ),
    );
  }
}
