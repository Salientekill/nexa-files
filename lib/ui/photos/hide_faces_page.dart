import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/faces.dart';
import '../../core/fs.dart';
import '../../core/hide.dart';
import '../../core/photo_ai.dart';
import '../../core/photo_out.dart';
import '../../l10n/l10n.dart';
import '../editors/photo_ai_page.dart' show preparePhotoModel;
import '../shrink/shrink_parts.dart' show ShrinkButtons;
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'photo_parts.dart';

/// Acha os rostos e os cobre; também cobre o que a pessoa marcar com o dedo.
class HideFacesPage extends StatefulWidget {
  const HideFacesPage({super.key, required this.path});
  final String path;

  @override
  State<HideFacesPage> createState() => _HideFacesPageState();
}

class _HideFacesPageState extends State<HideFacesPage> with PhotoWork {
  final _view = TransformationController();
  final _spots = <HiddenSpot>[];
  final _tiny = <HiddenSpot, ui.Image>{};
  final _undo = <void Function()>[];
  ui.Image? _photo;
  bool _broken = false, _searched = false, _marking = false;
  var _style = HideStyle.squares;
  Offset? _from, _to; // o que está sendo marcado agora, em pontos da foto

  int get _faces => _spots.where((s) => !s.free).length;
  int get _hidden => _spots.where((s) => s.hidden).length;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _view.dispose();
    _photo?.dispose();
    for (final i in _tiny.values) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _open() async {
    try {
      final photo = await decodePhoto(widget.path);
      if (!mounted) return photo.dispose();
      setState(() => _photo = photo);
    } on Object {
      if (mounted) setState(() => _broken = true);
      return;
    }
    await _search();
  }

  Future<void> _search() => doing(() async {
    final ready = await preparePhotoModel(
      context,
      PhotoModel.faces,
      cancelled: () => stopped,
      onDownload: () => setState(() => workLabel = context.l10n.photoAiDownloading),
      onProgress: (p) {
        if (mounted) setState(() => workProgress = p);
      },
    );
    if (!mounted) return;
    if (!ready) return setState(() => _marking = true); // sem o modelo, ainda dá para cobrir com o dedo
    setState(() {
      workLabel = context.l10n.facesLooking;
      workProgress = null;
    });
    final faces = await findFaces(_photo!);
    for (final f in faces) {
      await _addSpot(HiddenSpot(faceCover(f).intersect(_all)));
    }
    if (mounted) setState(() => _searched = true);
  }, label: context.l10n.facesLooking);

  Rect get _all => Offset.zero & Size(_photo!.width.toDouble(), _photo!.height.toDouble());

  Future<void> _addSpot(HiddenSpot s) async {
    if (s.box.width < 4 || s.box.height < 4) return;
    final tiny = await tinyCopy(_photo!, s.box);
    if (!mounted) return tiny.dispose();
    setState(() {
      _tiny[s] = tiny;
      _spots.add(s);
    });
  }

  void _tap(Offset p) {
    // O menor primeiro: um rosto pode estar dentro de uma área grande marcada à mão.
    final hit = _spots.where((s) => s.box.contains(p)).toList()
      ..sort((a, b) => (a.box.width * a.box.height).compareTo(b.box.width * b.box.height));
    if (hit.isNotEmpty) _toggle(hit.first);
  }

  void _toggle(HiddenSpot s) => setState(() {
    if (s.free) {
      final at = _spots.indexOf(s);
      _spots.removeAt(at);
      _undo.add(() => _spots.insert(min(at, _spots.length), s));
    } else {
      s.hidden = !s.hidden;
      _undo.add(() => s.hidden = !s.hidden);
    }
  });

  Future<void> _mark() async {
    final from = _from, to = _to;
    _from = _to = null;
    if (from == null || to == null) return;
    final s = HiddenSpot(Rect.fromPoints(from, to).intersect(_all), free: true);
    if (s.box.shortestSide < _all.longestSide * .008) return setState(() {}); // um toque sem arrastar
    await _addSpot(s);
    _undo.add(() => _spots.remove(s));
    if (mounted) setState(() {});
  }

  void _paint(ui.Canvas c, Rect to) {
    c
      ..save()
      ..clipRect(to)
      ..translate(to.left, to.top)
      ..scale(to.width / _photo!.width)
      ..drawImage(_photo!, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
    for (final (i, s) in _spots.indexed) {
      if (s.hidden) paintHidden(c, s, _tiny[s]!, _style, i);
    }
    c.restore();
  }

  Future<void> _export({required bool share}) => doing(() async {
    final l = context.l10n;
    final out = await renderImage(_photo!.width, _photo!.height, _paint);
    final bytes = await encodeJpeg(out, quality: 93);
    out.dispose();
    final name = photoName(widget.path, l.facesName);
    share ? await sharePhoto(bytes, name) : await savePhoto(bytes, widget.path, name);
  }, label: context.l10n.photoAiWorking);

  Widget _stage() => LayoutBuilder(
    builder: (context, box) {
      final shown = Alignment.center.inscribe(
        applyBoxFit(BoxFit.contain, _all.size, box.biggest).destination,
        Offset.zero & box.biggest,
      );
      final k = shown.width / _all.width, l = context.l10n;
      Offset at(Offset p) => (_view.toScene(p) - shown.topLeft) / k;
      return GestureDetector(
        onTapUp: busy ? null : (d) => _tap(at(d.localPosition)),
        child: InteractiveViewer(
          transformationController: _view,
          panEnabled: !_marking,
          maxScale: 8,
          onInteractionStart: (d) {
            if (!_marking || busy || d.pointerCount > 1) return;
            setState(() => _from = _to = at(d.localFocalPoint));
          },
          onInteractionUpdate: (d) {
            if (d.pointerCount > 1) _from = _to = null; // dois dedos: zoom
            if (_from != null) setState(() => _to = at(d.localFocalPoint));
          },
          onInteractionEnd: (_) => _mark(),
          child: Stack(
            children: [
              CustomPaint(
                size: box.biggest,
                painter: _FacesPainter(
                  (c) => _paint(c, shown),
                  spots: _spots,
                  origin: shown.topLeft,
                  scale: k,
                  marking: _from != null && _to != null ? Rect.fromPoints(_from!, _to!) : null,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              // Para quem usa o leitor de tela.
              for (final (i, s) in _spots.indexed)
                Positioned.fromRect(
                  rect: Rect.fromLTWH(
                    s.box.left * k,
                    s.box.top * k,
                    s.box.width * k,
                    s.box.height * k,
                  ).shift(shown.topLeft),
                  child: Semantics(
                    button: true,
                    toggled: s.hidden,
                    label: s.free ? l.facesArea : l.facesFace(i + 1),
                    onTap: busy ? null : () => _toggle(s),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  String _status(AppLocalizations l) {
    if (_marking) return l.facesMarkHint;
    if (!_searched) return '';
    return _faces == 0 ? l.facesNone : '${l.facesFound(_faces)} · ${l.facesHidden(_hidden)}';
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme, can = !busy && _photo != null && _hidden > 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.facesTitle),
        actions: [
          IconButton(
            tooltip: l.timelineUndo,
            icon: const LineIcon(Icons.undo_rounded),
            onPressed: _undo.isEmpty || busy ? null : () => setState(() => _undo.removeLast()()),
          ),
        ],
      ),
      body: _broken
          ? EmptyState(icon: Icons.broken_image_rounded, title: l.timelineOpenFailed(baseName(widget.path)))
          : _photo == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _stage(),
                        if (busy)
                          PhotoBusy(
                            label: workLabel ?? '',
                            progress: workProgress,
                            onStop: workProgress == null ? null : () => stopped = true,
                          ),
                      ],
                    ),
                  ),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: Column(
                        children: [
                          PhotoControls(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Semantics(
                                    liveRegion: true,
                                    child: Text(_status(l), style: TextStyle(color: scheme.onSurfaceVariant)),
                                  ),
                                  const SizedBox(height: 12),
                                  PhotoSegments<HideStyle>(
                                    values: {
                                      HideStyle.squares: l.facesSquares,
                                      HideStyle.blur: l.facesBlur,
                                      HideStyle.emoji: l.facesEmoji,
                                    },
                                    value: _style,
                                    onChanged: busy ? null : (v) => setState(() => _style = v),
                                  ),
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: TextButton.icon(
                                      onPressed: busy ? null : () => setState(() => _marking = !_marking),
                                      icon: LineIcon(_marking ? Icons.check_rounded : Icons.edit_rounded, size: 20),
                                      label: Text(_marking ? l.facesMarkDone : l.facesMark),
                                    ),
                                  ),
                                  if (_searched)
                                    Text(
                                      l.facesCheck,
                                      style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          ShrinkButtons(
                            onShare: can ? () => _export(share: true) : null,
                            onSave: can ? () => _export(share: false) : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _FacesPainter extends CustomPainter {
  const _FacesPainter(
    this.photo, {
    required this.spots,
    required this.origin,
    required this.scale,
    required this.marking,
    required this.color,
  });
  final void Function(Canvas) photo;
  final List<HiddenSpot> spots;
  final Offset origin;
  final double scale;
  final Rect? marking;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    photo(canvas);
    Paint pen(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    Rect on(Rect r) => Rect.fromLTWH(r.left * scale, r.top * scale, r.width * scale, r.height * scale).shift(origin);
    for (final s in spots) {
      final box = on(s.box), shape = RRect.fromRectAndRadius(box, Radius.circular(box.shortestSide * .16));
      if (s.hidden) {
        canvas.drawRRect(shape, pen(color));
        continue;
      }
      for (final m in (Path()..addRRect(shape)).computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 10) {
          canvas.drawPath(m.extractPath(d, d + 6), pen(Colors.white));
        }
      }
    }
    if (marking case final r?) {
      canvas
        ..drawRect(on(r), Paint()..color = color.withValues(alpha: .35))
        ..drawRect(on(r), pen(color));
    }
  }

  @override
  bool shouldRepaint(_FacesPainter old) => true;
}
