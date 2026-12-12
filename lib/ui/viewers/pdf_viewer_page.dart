import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/fs.dart';
import '../tools/pdf_flows.dart';
import '../widgets/common.dart';

/// Leitor de PDF: rolagem contínua, pinça para zoom, busca de texto com destaque, modo noturno,
/// ir para página, extrair páginas e PDFs com senha.
class PdfViewerPage extends StatefulWidget {
  const PdfViewerPage({super.key, required this.path});
  final String path;

  @override
  State<PdfViewerPage> createState() => _PdfViewerPageState();
}

class _PdfViewerPageState extends State<PdfViewerPage> {
  final _ctrl = PdfViewerController();
  late final _searcher = PdfTextSearcher(_ctrl)..addListener(_update);
  final _query = TextEditingController();
  bool _searching = false, _night = false;
  int? _page;
  int _pages = 0;

  void _update() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _searcher
      ..removeListener(_update)
      ..dispose();
    _query.dispose();
    super.dispose();
  }

  Future<String?> _askPassword() => promptText(context, 'PDF protegido', label: 'Senha', ok: 'Abrir', obscure: true);

  Future<void> _goTo() async {
    final text = await promptText(
      context,
      'Ir para a página',
      label: '1 a $_pages',
      ok: 'Ir',
      validate: (t) {
        final n = int.tryParse(t.trim());
        return n == null || n < 1 || n > _pages ? 'Digite um número de 1 a $_pages' : null;
      },
    );
    if (text != null) await _ctrl.goToPage(pageNumber: int.parse(text.trim()));
  }

  void _closeSearch() {
    _searcher.resetTextSearch();
    _query.clear();
    setState(() => _searching = false);
  }

  PreferredSizeWidget _searchBar() {
    final matches = _searcher.matches;
    final current = _searcher.currentIndex;
    final count = _query.text.isEmpty
        ? ''
        : _searcher.isSearching
        ? '…'
        : matches.isEmpty
        ? '0'
        : '${(current ?? 0) + 1}/${matches.length}';
    return AppBar(
      leading: IconButton(tooltip: 'Fechar busca', icon: const Icon(Icons.close_rounded), onPressed: _closeSearch),
      title: TextField(
        controller: _query,
        autofocus: true,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Buscar no PDF',
          suffixText: count,
          filled: false,
          border: InputBorder.none,
        ),
        onChanged: (t) => t.trim().isEmpty
            ? _searcher.resetTextSearch()
            : _searcher.startTextSearch(t.trim(), caseInsensitive: true, startPageNumber: _page),
      ),
      actions: [
        IconButton(
          tooltip: 'Anterior',
          icon: const Icon(Icons.keyboard_arrow_up_rounded),
          onPressed: matches.isEmpty ? null : _searcher.goToPrevMatch,
        ),
        IconButton(
          tooltip: 'Próximo',
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          onPressed: matches.isEmpty ? null : _searcher.goToNextMatch,
        ),
      ],
    );
  }

  PreferredSizeWidget _mainBar() => AppBar(
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(baseName(widget.path), style: const TextStyle(fontSize: 17), overflow: TextOverflow.ellipsis),
        if (_pages > 0)
          Text(
            'Página ${_page ?? 1} de $_pages',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
      ],
    ),
    actions: [
      IconButton(
        tooltip: 'Buscar',
        icon: const Icon(Icons.search_rounded),
        onPressed: () => setState(() => _searching = true),
      ),
      IconButton(
        tooltip: _night ? 'Modo normal' : 'Modo noturno',
        icon: Icon(_night ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
        onPressed: () => setState(() => _night = !_night),
      ),
      PopupMenuButton<String>(
        onSelected: (v) => switch (v) {
          'goto' => _goTo(),
          'extract' => extractPagesFlow(context, widget.path, _pages),
          'share' => SharePlus.instance.share(ShareParams(files: [XFile(widget.path)])),
          _ => null,
        },
        itemBuilder: (_) => [
          if (_pages > 1)
            const PopupMenuItem(
              value: 'goto',
              child: ListTile(leading: Icon(Icons.low_priority_rounded), title: Text('Ir para a página')),
            ),
          if (_pages > 0)
            const PopupMenuItem(
              value: 'extract',
              child: ListTile(leading: Icon(Icons.content_copy_rounded), title: Text('Extrair páginas')),
            ),
          const PopupMenuItem(
            value: 'share',
            child: ListTile(leading: Icon(Icons.share_rounded), title: Text('Compartilhar')),
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: _searching ? _searchBar() : _mainBar(),
      body: PdfViewer.file(
        widget.path,
        controller: _ctrl,
        passwordProvider: _askPassword,
        params: PdfViewerParams(
          backgroundColor: scheme.surfaceContainerLowest,
          darkMode: _night ? const PdfDarkModeSettings() : null,
          pagePaintCallbacks: [_searcher.pageTextMatchPaintCallback],
          onViewerReady: (doc, ctrl) => setState(() {
            _pages = doc.pages.length;
            _page = ctrl.pageNumber;
          }),
          onPageChanged: (n) => setState(() => _page = n),
          viewerOverlayBuilder: (context, size, handleLinkTap) => [
            PdfViewerScrollThumb(
              controller: _ctrl,
              orientation: ScrollbarOrientation.right,
              thumbSize: const Size(48, 30),
              thumbBuilder: (context, size, page, controller) => DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(15)),
                ),
                child: Center(
                  child: Text(
                    '$page',
                    style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
          errorBannerBuilder: (context, error, stack, ref) => EmptyState(
            icon: Icons.picture_as_pdf_rounded,
            title: 'Não foi possível abrir o PDF',
            message: 'O arquivo pode estar corrompido ou protegido por senha.',
          ),
        ),
      ),
    );
  }
}
