import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/scan/scan_session.dart';
import '../../core/scan/sheet_render.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';
import 'corners_page.dart';
import 'scan_pages_page.dart';

/// Uma página endireitada: filtro, cantos, giro. Devolve true para refazer a foto.
class ScanEditPage extends StatefulWidget {
  const ScanEditPage({super.key, required this.session, required this.page, required this.camera});
  final ScanSession session;
  final ScanPage page;
  final bool camera;

  @override
  State<ScanEditPage> createState() => _ScanEditPageState();
}

class _ScanEditPageState extends State<ScanEditPage> {
  Map<ScanFilter, Uint8List>? _thumbs;
  int _working = 0;

  ScanPage get _page => widget.page;

  @override
  void initState() {
    super.initState();
    _loadThumbs();
  }

  Future<void> _loadThumbs() async {
    final thumbs = await widget.session.filterThumbs(_page);
    if (mounted) setState(() => _thumbs = thumbs);
  }

  Future<void> _run(Future<void> Function() change) async {
    setState(() => _working++);
    try {
      await change();
    } on Object catch (e) {
      if (mounted) showSnack(context, context.l10n.scanPhotoFailed(describeError(e)));
    } finally {
      if (mounted) setState(() => _working--);
    }
  }

  void _setFilter(ScanFilter f) {
    if (_page.filter == f) return;
    widget.session.filter = f;
    _page.filter = f;
    _run(() => widget.session.update(_page));
  }

  Future<void> _corners() => _run(() async {
    await editCorners(context, widget.session, _page);
    await _loadThumbs();
  });

  Future<void> _rotate() => _run(() async {
    _page.turns = (_page.turns + 1) % 4;
    await widget.session.update(_page);
    await _loadThumbs();
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) {
        final pages = widget.session.pages, preview = _page.preview;
        return Scaffold(
          appBar: AppBar(
            title: Text(l.scanPageOf(pages.indexOf(_page) + 1, pages.length)),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(3),
              child: SizedBox(height: 3, child: _working > 0 ? const LinearProgressIndicator() : null),
            ),
            actions: [
              IconButton(
                tooltip: l.delete,
                onPressed: () {
                  removeScanPage(context, widget.session, _page);
                  Navigator.pop(context);
                },
                icon: const LineIcon(Icons.delete_outline_rounded),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: preview == null
                      ? const Center(child: CircularProgressIndicator())
                      : InteractiveViewer(
                          maxScale: 5,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                            child: Center(child: Image.memory(preview, gaplessPlayback: true)),
                          ),
                        ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      for (final f in ScanFilter.values)
                        _FilterTile(
                          label: f.label(l),
                          thumb: _thumbs?[f],
                          selected: _page.filter == f,
                          onTap: () => _setFilter(f),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 16, 16),
                  child: Row(
                    children: [
                      _tool(Icons.crop_rounded, l.scanCorners, _corners),
                      _tool(Icons.rotate_right_rounded, l.scanRotate, _rotate),
                      if (widget.camera)
                        _tool(Icons.photo_camera_rounded, l.scanRetake, () => Navigator.pop(context, true)),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: widget.camera ? 2 : 1,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 52),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: Text(l.scanDone),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          backgroundColor: scheme.surface,
        );
      },
    );
  }

  Widget _tool(IconData icon, String label, VoidCallback onTap) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            LineIcon(icon, size: 22),
            const SizedBox(height: 4),
            FittedBox(
              child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FilterTile extends StatelessWidget {
  const _FilterTile({required this.label, required this.thumb, required this.selected, required this.onTap});
  final String label;
  final Uint8List? thumb;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            children: [
              Container(
                width: 74,
                height: 60,
                clipBehavior: Clip.antiAlias,
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant, width: 2),
                ),
                decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(10)),
                child: thumb == null
                    ? null
                    : Image.memory(thumb!, fit: BoxFit.cover, alignment: Alignment.topCenter, gaplessPlayback: true),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
