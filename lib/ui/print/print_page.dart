import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/pdf_tools.dart' show PreparedImage, sheetsToPdf;
import '../../core/photo_ai.dart' show decodePhoto, renderImage;
import '../../core/photo_android.dart' show printPdf;
import '../../core/photo_out.dart' show encodeJpeg;
import '../../core/print_layout.dart';
import '../../l10n/l10n.dart';
import '../media/media_parts.dart' show MediaButton;
import '../photos/photo_parts.dart';
import '../widgets/common.dart';
import '../widgets/file_picker_page.dart';
import 'print_flow.dart' show printPhotoExts;

const _most = 60; // mais que isso é álbum inteiro: a impressora do celular não dá conta

Future<void> printPhotosFlow(BuildContext context) async {
  final picked = await pickFiles(
    context,
    FileKind.image,
    multiple: true,
    exts: printPhotoExts,
    title: context.l10n.printPick,
  );
  if (picked != null && picked.isNotEmpty && context.mounted) await openPrintPhotos(context, picked);
}

Future<void> openPrintPhotos(BuildContext context, List<String> paths) {
  if (paths.length > _most) showSnack(context, context.l10n.printTooMany(_most));
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => PrintPhotosPage(paths: paths.take(_most).toList())));
}

/// Quantas fotos por folha e em qual papel; a impressora é escolhida depois, na tela do Android.
class PrintPhotosPage extends StatefulWidget {
  const PrintPhotosPage({super.key, required this.paths});
  final List<String> paths;

  @override
  State<PrintPhotosPage> createState() => _PrintPhotosPageState();
}

class _PrintPhotosPageState extends State<PrintPhotosPage> with PhotoWork {
  late int _per = printPerSheet.firstWhere((n) => n >= widget.paths.length, orElse: () => printPerSheet.last);
  var _paper = PrintPaper.a4;
  bool _fill = true;
  int _page = 0;
  final _small = <String, ui.Image>{};
  final _broken = <String>{};

  List<String> get _good => [
    for (final p in widget.paths)
      if (!_broken.contains(p)) p,
  ];
  List<List<String>> get _sheets => printPages(_good, _per);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    for (final p in widget.paths) {
      try {
        final image = await decodePhoto(p, 640);
        if (!mounted) return image.dispose();
        setState(() => _small[p] = image);
      } on Object {
        if (!mounted) return;
        setState(() {
          _broken.add(p);
          _page = 0;
        });
      }
    }
  }

  @override
  void dispose() {
    for (final i in _small.values) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _print() => doing(() async {
    final sheet = printSheet(_paper, _per), pages = <PreparedImage>[], sheets = _sheets;
    final side = sheet.cells.first.longestSide.round();
    final l = context.l10n;
    for (final (i, photos) in sheets.indexed) {
      if (stopped) return;
      setState(() => workProgress = i / sheets.length);
      final images = <String, ui.Image>{};
      try {
        for (final p in photos.toSet()) {
          // Para encher o lugar, a foto precisa de um pouco mais que ele.
          images[p] = await decodePhoto(p, (side * (_fill ? 1.4 : 1)).round());
        }
        final page = await renderImage(sheet.width, sheet.height, (c, all) {
          c.drawRect(all, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
          for (final (k, p) in photos.indexed) {
            paintPrint(c, sheet.cells[k], images[p]!, fill: _fill);
          }
        });
        final jpeg = await encodeJpeg(page);
        page.dispose();
        pages.add((jpeg, sheet.width, sheet.height));
      } finally {
        for (final image in images.values) {
          image.dispose();
        }
      }
    }
    final file = joinPath((await work).path, 'fotos.pdf');
    await sheetsToPdf(pages, _paper.width, file);
    if (!stopped) await printPdf(file, l.printJob, width: _paper.width, height: _paper.height);
  }, label: context.l10n.printPreparing);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme, sheets = _sheets;
    final none = _good.isEmpty;
    final page = min(_page, sheets.length - 1);
    final count = _good.length == 1 ? _per : _good.length;
    return Scaffold(
      appBar: AppBar(title: Text(l.printTitle)),
      body: none
          ? EmptyState(icon: Icons.broken_image_rounded, title: l.printCannotOpen)
          : Stack(
              children: [
                SafeArea(
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                          child: PageView.builder(
                            itemCount: sheets.length,
                            onPageChanged: (i) => setState(() => _page = i),
                            itemBuilder: (_, i) => Center(
                              child: AspectRatio(
                                aspectRatio: _paper.width / _paper.height,
                                child: Semantics(
                                  image: true,
                                  label: l.printSheetOf(i + 1, sheets.length),
                                  child: CustomPaint(
                                    painter: _SheetPainter(printSheet(_paper, _per), sheets[i], Map.of(_small), _fill),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (sheets.length > 1)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            l.printSheetOf(page + 1, sheets.length),
                            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                          ),
                        ),
                      PhotoControls(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 12,
                            children: [
                              PhotoSection(
                                l.printPerSheet,
                                child: PhotoSegments<int>(
                                  values: {for (final n in printPerSheet) n: '$n'},
                                  value: _per,
                                  onChanged: busy
                                      ? null
                                      : (n) => setState(() {
                                          _per = n;
                                          _page = 0;
                                        }),
                                ),
                              ),
                              PhotoSection(
                                l.printPaper,
                                child: PhotoSegments<PrintPaper>(
                                  values: {
                                    PrintPaper.a4: 'A4',
                                    PrintPaper.photo: '10×15',
                                    PrintPaper.letter: l.printLetter,
                                  },
                                  value: _paper,
                                  onChanged: busy ? null : (p) => setState(() => _paper = p),
                                ),
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(l.printFill),
                                subtitle: Text(l.printFillHint),
                                value: _fill,
                                onChanged: busy ? null : (v) => setState(() => _fill = v),
                              ),
                              Text(
                                '${l.printCount(count)} ${l.printSheets(sheets.length)} ${l.printNext}',
                                style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ),
                      MediaButton(icon: Icons.print_rounded, label: l.printGo, onTap: busy ? null : _print),
                    ],
                  ),
                ),
                if (busy)
                  Positioned.fill(
                    child: PhotoBusy(label: workLabel ?? '', progress: workProgress),
                  ),
              ],
            ),
    );
  }
}

class _SheetPainter extends CustomPainter {
  const _SheetPainter(this.sheet, this.photos, this.images, this.fill);
  final PrintSheet sheet;
  final List<String> photos;
  final Map<String, ui.Image> images;
  final bool fill;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / sheet.width;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
        Paint()..color = const Color(0xFFFFFFFF),
      )
      ..scale(k);
    for (final (i, p) in photos.indexed) {
      final image = images[p];
      if (image == null) {
        canvas.drawRect(sheet.cells[i], Paint()..color = const Color(0xFFE5E7EB)); // ainda abrindo
      } else {
        paintPrint(canvas, sheet.cells[i], image, fill: fill);
      }
    }
  }

  @override
  bool shouldRepaint(_SheetPainter old) =>
      old.sheet != sheet || old.photos != photos || old.images.length != images.length || old.fill != fill;
}
