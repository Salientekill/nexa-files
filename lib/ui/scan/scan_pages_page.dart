import 'package:material_ui/material_ui.dart';

import '../../core/scan/scan_session.dart';
import '../../core/scan/sheet_render.dart';
import '../../l10n/l10n.dart';
import '../text_reader/pages_text_flow.dart';
import '../text_reader/reader_common.dart' show ReaderButton;
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'scan_edit_page.dart';
import 'scan_flow.dart';
import 'scan_save_sheet.dart';

extension ScanFilterLabel on ScanFilter {
  String label(AppLocalizations l) => switch (this) {
    ScanFilter.document => l.scanFilterDocument,
    ScanFilter.original => l.scanFilterOriginal,
    ScanFilter.gray => l.scanFilterGray,
    ScanFilter.blackWhite => l.scanFilterBw,
  };
}

/// As páginas do documento: ordem, edição e salvar. Devolve true quando salvou.
class ScanPagesPage extends StatefulWidget {
  const ScanPagesPage({super.key, required this.session, required this.dir, this.camera = false});
  final ScanSession session;
  final String dir;

  /// Aberta por cima da câmera: "Outra página" volta para ela.
  final bool camera;

  @override
  State<ScanPagesPage> createState() => _ScanPagesPageState();
}

class _ScanPagesPageState extends State<ScanPagesPage> {
  ScanSession get _session => widget.session;

  Future<void> _add() async {
    if (widget.camera) return Navigator.pop(context);
    await addScanPhotos(context, _session);
  }

  Future<void> _edit(ScanPage page) async {
    final retake = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ScanEditPage(session: _session, page: page, camera: widget.camera),
      ),
    );
    if (retake != true || !mounted) return;
    _session.retake = page;
    Navigator.pop(context);
  }

  void _remove(ScanPage page) => removeScanPage(context, _session, page);

  Future<void> _save() async {
    if (await showScanSaveSheet(context, _session, widget.dir) && mounted) Navigator.pop(context, true);
  }

  Future<void> _readText() => pagesTextFlow(
    context,
    () async => [for (final (jpeg, _, _) in await _session.export(ScanQuality.high)) jpeg],
    name: context.l10n.readerPagesTitle,
    dir: widget.dir,
  );

  Future<void> _filterAll(ScanFilter filter) async {
    _session.filter = filter;
    for (final p in [..._session.pages]) {
      p.filter = filter;
      await _session.update(p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) {
        final pages = _session.pages;
        return PopScope(
          canPop: widget.camera || pages.isEmpty,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            final nav = Navigator.of(context);
            if (await confirmDiscardScan(context, _session)) nav.pop();
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(l.scanPagesCount(pages.length)),
              actions: [
                if (pages.isNotEmpty)
                  PopupMenuButton<ScanFilter>(
                    onSelected: _filterAll,
                    itemBuilder: (_) => [
                      PopupMenuItem(enabled: false, child: Text(l.scanFilterAll)),
                      for (final f in ScanFilter.values) PopupMenuItem(value: f, child: Text(f.label(l))),
                    ],
                  ),
              ],
            ),
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 220,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: .66,
                      ),
                      itemCount: pages.length + 1,
                      itemBuilder: (context, i) => i == pages.length
                          ? _AddTile(onTap: _add)
                          : _PageTile(
                              key: ObjectKey(pages[i]),
                              session: _session,
                              page: pages[i],
                              index: i,
                              onTap: () => _edit(pages[i]),
                              onRemove: () => _remove(pages[i]),
                            ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: Column(
                      spacing: 12,
                      children: [
                        ReaderButton(
                          label: l.readerCopyPages(pages.length),
                          icon: Icons.format_shapes_rounded,
                          onPressed: pages.isEmpty ? null : _readText,
                        ),
                        ReaderButton(
                          label: l.save,
                          icon: Icons.check_rounded,
                          main: true,
                          onPressed: pages.isEmpty ? null : _save,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Tira a página, com desfazer.
void removeScanPage(BuildContext context, ScanSession session, ScanPage page) {
  final at = session.pages.indexOf(page);
  session.remove(page);
  showSnack(
    context,
    context.l10n.scanPageRemoved(at + 1),
    action: (context.l10n.viewerUndo, () => session.restore(page, at)),
  );
}

class _PageTile extends StatelessWidget {
  const _PageTile({
    super.key,
    required this.session,
    required this.page,
    required this.index,
    required this.onTap,
    required this.onRemove,
  });
  final ScanSession session;
  final ScanPage page;
  final int index;
  final VoidCallback onTap, onRemove;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme, last = session.pages.length - 1;
    final preview = page.preview;
    final sheet = preview == null
        ? const Center(child: CircularProgressIndicator())
        : ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.memory(preview, fit: BoxFit.contain, cacheWidth: 480, gaplessPlayback: true),
          );
    Widget card({bool lifted = false}) => Material(
      color: scheme.surfaceContainerHigh,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: lifted ? scheme.primary : scheme.outlineVariant, width: lifted ? 2 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Expanded(
              child: Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: sheet),
            ),
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      '${index + 1}',
                      semanticsLabel: l.scanPageOf(index + 1, last + 1),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  PopupMenuButton<VoidCallback>(
                    icon: LineIcon(Icons.drag_handle_rounded, size: 20, color: scheme.onSurfaceVariant),
                    onSelected: (f) => f(),
                    itemBuilder: (_) => [
                      if (index > 0)
                        PopupMenuItem(value: () => session.move(page, index - 1), child: Text(l.scanMoveBack)),
                      if (index < last)
                        PopupMenuItem(value: () => session.move(page, index + 1), child: Text(l.scanMoveNext)),
                      PopupMenuItem(value: onRemove, child: Text(l.delete)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return LayoutBuilder(
      builder: (_, box) => DragTarget<ScanPage>(
        onWillAcceptWithDetails: (d) {
          if (d.data != page) session.move(d.data, session.pages.indexOf(page));
          return true;
        },
        builder: (_, _, _) => LongPressDraggable<ScanPage>(
          data: page,
          feedback: SizedBox.fromSize(size: box.biggest, child: card(lifted: true)),
          childWhenDragging: Opacity(opacity: .3, child: card()),
          child: card(),
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _DashedBorder(scheme.outline),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LineIcon(Icons.add_rounded, size: 30, color: scheme.primary),
              const SizedBox(height: 8),
              Text(
                context.l10n.scanAddPage,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(1), const Radius.circular(16)));
    for (final m in outline.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 11) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
