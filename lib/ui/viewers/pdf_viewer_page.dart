import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../sign/sign_page.dart';
import '../sign/sign_sheets.dart' show restoredPdf;
import '../tools/pdf_flows.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

/// Assina o PDF e mostra o resultado.
Future<void> signAndOpenPdf(BuildContext context, String path) async {
  final nav = Navigator.of(context);
  final signed = await signPdfFlow(context, path);
  if (signed != null) await nav.push(MaterialPageRoute<void>(builder: (_) => PdfViewerPage(path: signed)));
}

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
  String? _password;

  /// Muda quando o arquivo é trocado pelo assinado: relê em vez de usar o que já estava na memória.
  int _version = 0;

  void _update() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    restoredPdf.addListener(_restored);
  }

  void _restored() {
    if (restoredPdf.value?.$1 == widget.path) setState(() => _version++);
  }

  Future<void> _sign() async {
    final nav = Navigator.of(context);
    final signed = await signPdfFlow(context, widget.path, password: _password);
    if (signed == null || !mounted) return;
    if (signed == widget.path) return setState(() => _version++);
    await nav.pushReplacement(MaterialPageRoute<void>(builder: (_) => PdfViewerPage(path: signed)));
  }

  @override
  void dispose() {
    restoredPdf.removeListener(_restored);
    _searcher
      ..removeListener(_update)
      ..dispose();
    _query.dispose();
    super.dispose();
  }

  Future<String?> _askPassword() async => _password = await promptText(
    context,
    context.l10n.viewerPdfProtected,
    label: context.l10n.viewerPassword,
    ok: context.l10n.open,
    obscure: true,
  );

  Future<void> _goTo() async {
    final text = await promptText(
      context,
      context.l10n.viewerGoToPage,
      label: context.l10n.viewerRangeLabel(_pages),
      ok: context.l10n.viewerGo,
      validate: (t) {
        final n = int.tryParse(t.trim());
        return n == null || n < 1 || n > _pages ? context.l10n.viewerEnterNumberRange(_pages) : null;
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
      leading: IconButton(
        tooltip: context.l10n.viewerCloseSearch,
        icon: const LineIcon(Icons.close_rounded),
        onPressed: _closeSearch,
      ),
      title: TextField(
        controller: _query,
        autofocus: true,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: context.l10n.viewerSearchPdf,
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
          tooltip: context.l10n.viewerPrevious,
          icon: const LineIcon(Icons.keyboard_arrow_up_rounded),
          onPressed: matches.isEmpty ? null : _searcher.goToPrevMatch,
        ),
        IconButton(
          tooltip: context.l10n.viewerNextMatch,
          icon: const LineIcon(Icons.keyboard_arrow_down_rounded),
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
            context.l10n.viewerPageOf(_page ?? 1, _pages),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    ),
    actions: [
      IconButton(
        tooltip: context.l10n.viewerSearch,
        icon: const LineIcon(Icons.search_rounded),
        onPressed: () => setState(() => _searching = true),
      ),
      IconButton(
        tooltip: context.l10n.signTool,
        icon: const LineIcon(Icons.edit_rounded),
        onPressed: _pages == 0 ? null : _sign,
      ),
      PopupMenuButton<String>(
        onSelected: (v) => switch (v) {
          'night' => setState(() => _night = !_night),
          'goto' => _goTo(),
          'extract' => extractPagesFlow(context, widget.path, _pages),
          'share' => SharePlus.instance.share(ShareParams(files: [XFile(widget.path)])),
          _ => null,
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'night',
            child: ListTile(
              leading: LineIcon(_night ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
              title: Text(_night ? context.l10n.viewerNormalMode : context.l10n.viewerNightMode),
            ),
          ),
          if (_pages > 1)
            PopupMenuItem(
              value: 'goto',
              child: ListTile(
                leading: const LineIcon(Icons.low_priority_rounded),
                title: Text(context.l10n.viewerGoToPage),
              ),
            ),
          if (_pages > 0)
            PopupMenuItem(
              value: 'extract',
              child: ListTile(
                leading: const LineIcon(Icons.content_copy_rounded),
                title: Text(context.l10n.viewerExtractPages),
              ),
            ),
          PopupMenuItem(
            value: 'share',
            child: ListTile(leading: const LineIcon(Icons.share_rounded), title: Text(context.l10n.share)),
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
      body: PdfViewer(
        PdfDocumentRefFile(
          widget.path,
          passwordProvider: _askPassword,
          key: PdfDocumentRefKey(widget.path, [_version]),
        ),
        controller: _ctrl,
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
            title: context.l10n.viewerPdfOpenError,
            message: context.l10n.viewerPdfOpenErrorHint,
          ),
        ),
      ),
    );
  }
}
