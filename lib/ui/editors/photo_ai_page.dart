import 'dart:io' show FileSystemException;
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/photo_ai.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/file_picker_page.dart';
import 'image_editor_page.dart' show saveEditedImage;
import '../widgets/line_icon.dart';

enum _Back { none, white, black, blur, photo }

Uint8List _jpg((Uint8List, int, int) a) =>
    img.encodeJpg(img.Image.fromBytes(width: a.$2, height: a.$3, bytes: a.$1.buffer, numChannels: 4), quality: 95);

/// Baixa [model] na primeira vez, com a pessoa sabendo o tamanho. False = não vai usar.
Future<bool> preparePhotoModel(
  BuildContext context,
  PhotoModel model, {
  List<PhotoModel> also = const [], // baixados juntos, com uma pergunta só
  required bool Function() cancelled,
  required VoidCallback onDownload,
  required void Function(double) onProgress,
}) async {
  final models = [model, ...also], size = await PhotoModel.missingOf(models);
  if (size == 0) return true;
  if (!context.mounted) return false;
  final l = context.l10n;
  if (!await confirm(context, l.photoAiModelTitle, l.photoAiModelBody(formatBytes(size)), ok: l.photoAiModelGet)) {
    return false;
  }
  if (!context.mounted) return false;
  onDownload();
  await PhotoModel.download(models, cancelled: cancelled, onProgress: onProgress);
  return context.mounted;
}

/// Tirar o fundo e apagar objetos, tudo no aparelho.
class PhotoAiPage extends StatefulWidget {
  const PhotoAiPage({super.key, required this.path});
  final String path;

  @override
  State<PhotoAiPage> createState() => _PhotoAiPageState();
}

class _PhotoAiPageState extends State<PhotoAiPage> {
  final _view = TransformationController();
  final _undo = <ui.Image>[];
  ui.Image? _photo, _cut, _behind;
  _Back _back = _Back.none;
  ui.Path _strokes = ui.Path();
  bool _drawing = false, _marked = false, _erasing = true, _broken = false;
  double _brush = .05; // da maior medida da foto
  String? _busy;
  double? _progress;
  bool _cancelled = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final photo = await decodePhoto(widget.path);
      if (!mounted) return photo.dispose();
      setState(() => _photo = photo);
    } on Object {
      if (mounted) setState(() => _broken = true);
    }
  }

  @override
  void dispose() {
    _cancelled = true;
    _view.dispose();
    for (final i in [..._undo, _photo, _cut, _behind]) {
      i?.dispose();
    }
    super.dispose();
  }

  Future<bool> _prepare(PhotoModel model) {
    _cancelled = false;
    return preparePhotoModel(
      context,
      model,
      cancelled: () => _cancelled,
      onDownload: () => setState(() => _busy = context.l10n.photoAiDownloading),
      onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      },
    );
  }

  Future<void> _run(PhotoModel model, Future<void> Function() work) async {
    if (_busy != null) return;
    final l = context.l10n;
    setState(() => _busy = l.photoAiWorking);
    try {
      if (!await _prepare(model) || !mounted) return;
      setState(() {
        _busy = l.photoAiWorking;
        _progress = null;
      });
      await work();
    } on Object catch (e) {
      debugPrint('foto com IA: $e');
      if (mounted && !_cancelled) showSnack(context, l.photoAiFailed);
    } finally {
      if (mounted) {
        setState(() {
          _busy = null;
          _progress = null;
        });
      }
    }
  }

  Future<void> _removeDownload() async {
    final l = context.l10n, size = await photoAiUsage();
    if (!mounted) return;
    if (size == 0) return showSnack(context, l.photoAiNothingDownloaded);
    if (!await confirm(context, l.photoAiRemoveTitle, l.photoAiRemoveBody(formatBytes(size)), ok: l.greenRemove)) {
      return;
    }
    try {
      await removePhotoAi();
    } on FileSystemException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Future<void> _removeBackground() => _run(PhotoModel.cutout, () async {
    final cut = await removeBackground(_photo!);
    if (!mounted) return cut.dispose();
    setState(() {
      _cut?.dispose();
      _cut = cut;
    });
  });

  Future<void> _erase() => _run(PhotoModel.erase, () async {
    final photo = _photo!;
    final next = await eraseObject(photo, _strokes, _brushWidth);
    if (next == null) return;
    if (!mounted) return next.dispose();
    setState(() {
      _undo.add(photo);
      if (_undo.length > 4) _undo.removeAt(0).dispose(); // cada uma ocupa dezenas de MB
      _photo = next;
      _changed();
    });
  });

  void _changed() {
    _strokes = ui.Path();
    _marked = false;
    _cut?.dispose();
    _cut = null;
  }

  double get _brushWidth => _brush * max(_photo!.width, _photo!.height);

  Future<void> _pickBack(_Back b) async {
    if (b == _Back.photo) {
      final picked = await pickFiles(context, FileKind.image);
      if (picked == null || picked.isEmpty || !mounted) return;
      try {
        final image = await decodePhoto(picked.first);
        if (!mounted) return image.dispose();
        _behind?.dispose();
        _behind = image;
      } on Object {
        if (mounted) showSnack(context, context.l10n.timelineOpenFailed(baseName(picked.first)));
        return;
      }
    }
    setState(() => _back = b);
  }

  void _paintResult(ui.Canvas c, Rect all) {
    final photo = _photo!, cut = _erasing ? null : _cut;
    final from = Offset.zero & Size(photo.width.toDouble(), photo.height.toDouble());
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (cut == null) return c.drawImageRect(photo, from, all, paint);
    c
      ..save()
      ..clipRect(all);
    switch (_back) {
      case _Back.none:
        break;
      case _Back.white:
        c.drawRect(all, Paint()..color = const Color(0xFFFFFFFF));
      case _Back.black:
        c.drawRect(all, Paint()..color = const Color(0xFF000000));
      case _Back.blur:
        final s = all.longestSide * .02;
        c.drawImageRect(
          photo,
          from,
          all.inflate(s * 2), // sem isto a borda desfocada fica transparente
          Paint()
            ..filterQuality = FilterQuality.medium
            ..imageFilter = ui.ImageFilter.blur(sigmaX: s, sigmaY: s, tileMode: TileMode.clamp),
        );
      case _Back.photo:
        final b = _behind!, size = Size(b.width.toDouble(), b.height.toDouble());
        final fit = applyBoxFit(BoxFit.cover, size, all.size);
        c.drawImageRect(b, Alignment.center.inscribe(fit.source, Offset.zero & size), all, paint);
    }
    c
      ..drawImageRect(cut, from, all, paint)
      ..restore();
  }

  Future<void> _save() async {
    final l = context.l10n;
    final clear = !_erasing && _cut != null && _back == _Back.none;
    final png = clear || extensionOf(widget.path) == 'png';
    setState(() => _busy = l.photoAiWorking);
    try {
      final out = await renderImage(_photo!.width, _photo!.height, _paintResult);
      final data = await out.toByteData(format: png ? ui.ImageByteFormat.png : ui.ImageByteFormat.rawStraightRgba);
      final (w, h) = (out.width, out.height);
      out.dispose();
      final raw = data!.buffer.asUint8List();
      final bytes = png ? raw : await compute(_jpg, (raw, w, h));
      if (!mounted) return;
      await saveEditedImage(context, widget.path, bytes, png: png, copyOnly: max(w, h) >= maxPhotoSide);
      if (mounted) Navigator.pop(context);
    } on Object catch (e) {
      debugPrint('foto com IA, salvar: $e');
      if (mounted) showSnack(context, l.photoAiFailed);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  bool get _dirty => _undo.isNotEmpty || (!_erasing && _cut != null);

  Widget _canvas(ui.Image photo) => LayoutBuilder(
    builder: (_, box) {
      final size = Size(photo.width.toDouble(), photo.height.toDouble());
      final shown = Alignment.center.inscribe(
        applyBoxFit(BoxFit.contain, size, box.biggest).destination,
        Offset.zero & box.biggest,
      );
      final scale = shown.width / size.width;
      Offset at(Offset p) => (_view.toScene(p) - shown.topLeft) / scale;
      return InteractiveViewer(
        transformationController: _view,
        panEnabled: !_erasing,
        maxScale: 8,
        onInteractionStart: (d) {
          _drawing = _erasing && _busy == null && d.pointerCount == 1;
          if (!_drawing) return;
          final p = at(d.localFocalPoint);
          setState(() {
            _marked = true;
            // Um toque sem arrastar também marca.
            _strokes = ui.Path.from(_strokes)
              ..moveTo(p.dx, p.dy)
              ..lineTo(p.dx + .1, p.dy);
          });
        },
        onInteractionUpdate: (d) {
          if (d.pointerCount > 1) _drawing = false; // dois dedos: zoom
          if (!_drawing) return;
          final p = at(d.localFocalPoint);
          setState(() => _strokes = ui.Path.from(_strokes)..lineTo(p.dx, p.dy));
        },
        child: CustomPaint(
          size: box.biggest,
          painter: _PhotoPainter(
            shown,
            _paintResult,
            strokes: _erasing && _marked ? _strokes : null,
            width: _brushWidth,
            scale: scale,
          ),
        ),
      );
    },
  );

  Widget _eraseTools(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(l.photoAiEraseHint, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
      Row(
        children: [
          const LineIcon(Icons.brush_rounded, size: 18),
          Expanded(
            child: Slider(
              value: _brush,
              min: .01,
              max: .15,
              semanticFormatterCallback: (v) => l.photoAiBrush((v * 100).round()),
              onChanged: (v) => setState(() => _brush = v),
            ),
          ),
          TextButton(
            onPressed: _marked && _busy == null
                ? () => setState(() {
                    _strokes = ui.Path();
                    _marked = false;
                  })
                : null,
            child: Text(l.clear),
          ),
        ],
      ),
      FilledButton.icon(
        onPressed: _marked && _busy == null ? _erase : null,
        icon: const LineIcon(Icons.auto_fix_high_rounded),
        label: Text(l.photoAiEraseRun),
      ),
    ],
  );

  Widget _backTools(AppLocalizations l) => _cut == null
      ? FilledButton.icon(
          onPressed: _busy == null ? _removeBackground : null,
          icon: const LineIcon(Icons.auto_fix_high_rounded),
          label: Text(l.photoAiBackRun),
        )
      : SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 8,
            children: [
              for (final (b, name) in [
                (_Back.none, l.photoAiBackNone),
                (_Back.white, l.greenWhite),
                (_Back.black, l.greenBlack),
                (_Back.blur, l.photoAiBackBlur),
                (_Back.photo, l.greenPhoto),
              ])
                ChoiceChip(
                  label: Text(name),
                  selected: _back == b,
                  onSelected: _busy == null ? (_) => _pickBack(b) : null,
                ),
            ],
          ),
        );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, photo = _photo, busy = _busy;
    return PopScope(
      canPop: !_dirty && busy == null,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        // O modelo ainda está lendo a foto: só o download para na hora.
        if (_busy != null) return setState(() => _cancelled = true);
        final leave = await confirm(context, l.photoAiLeaveTitle, l.photoAiLeaveBody, destructive: true);
        if (leave && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.photoAiTitle),
          actions: [
            IconButton(
              tooltip: l.timelineUndo,
              icon: const LineIcon(Icons.undo_rounded),
              onPressed: _undo.isEmpty || busy != null
                  ? null
                  : () => setState(() {
                      _photo?.dispose();
                      _photo = _undo.removeLast();
                      _changed();
                    }),
            ),
            TextButton(onPressed: _dirty && busy == null ? _save : null, child: Text(l.save)),
            PopupMenuButton<void>(
              enabled: busy == null,
              itemBuilder: (_) => [PopupMenuItem(onTap: _removeDownload, child: Text(l.photoAiRemoveTitle))],
            ),
          ],
        ),
        body: _broken
            ? EmptyState(icon: Icons.broken_image_rounded, title: l.timelineOpenFailed(baseName(widget.path)))
            : photo == null
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _canvas(photo),
                          if (busy != null)
                            ColoredBox(
                              color: Colors.black54,
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 14,
                                  children: [
                                    CircularProgressIndicator(value: _progress),
                                    Text(busy, style: const TextStyle(color: Colors.white)),
                                    if (_progress != null)
                                      TextButton(onPressed: () => _cancelled = true, child: Text(l.cancel)),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          SegmentedButton<bool>(
                            segments: [
                              ButtonSegment(
                                value: true,
                                icon: const LineIcon(Icons.healing_rounded),
                                label: Text(l.photoAiErase),
                              ),
                              ButtonSegment(
                                value: false,
                                icon: const LineIcon(Icons.person_pin_rounded),
                                label: Text(l.photoAiBack),
                              ),
                            ],
                            selected: {_erasing},
                            onSelectionChanged: busy != null ? null : (s) => setState(() => _erasing = s.first),
                          ),
                          if (_erasing) _eraseTools(l) else _backTools(l),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _PhotoPainter extends CustomPainter {
  const _PhotoPainter(this.shown, this.result, {required this.strokes, required this.width, required this.scale});
  final Rect shown;
  final void Function(ui.Canvas, Rect) result;
  final ui.Path? strokes;
  final double width, scale;

  @override
  void paint(Canvas canvas, Size size) {
    // Xadrez: mostra o que ficou transparente.
    canvas
      ..save()
      ..clipRect(shown)
      ..drawRect(shown, Paint()..color = const Color(0xFF3A3A3A));
    const cell = 10.0;
    final light = Paint()..color = const Color(0xFF565656);
    for (var y = 0; y * cell < shown.height; y++) {
      for (var x = y % 2; x * cell < shown.width; x += 2) {
        canvas.drawRect(shown.topLeft + Offset(x * cell, y * cell) & const Size.square(cell), light);
      }
    }
    result(canvas, shown);
    if (strokes case final path?) {
      canvas
        ..translate(shown.left, shown.top)
        ..scale(scale)
        ..drawPath(
          path,
          Paint()
            ..color = const Color(0x99FF4081)
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PhotoPainter old) => true;
}
