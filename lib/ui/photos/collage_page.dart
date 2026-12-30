import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/collage.dart';
import '../../core/file_kinds.dart';
import '../../core/photo_ai.dart' show decodePhoto, renderImage;
import '../../core/photo_out.dart';
import '../../l10n/l10n.dart';
import '../shrink/shrink_parts.dart' show ShrinkButtons;
import '../widgets/common.dart';
import '../widgets/file_picker_page.dart';
import '../widgets/line_icon.dart';
import 'photo_parts.dart';

/// Escolhe de 2 a 9 fotos e abre a montagem.
Future<void> collageFlow(BuildContext context) async {
  final l = context.l10n;
  final picked = await pickFiles(context, FileKind.image, multiple: true, exts: collageExts, title: l.collagePick);
  if (picked == null || !context.mounted) return;
  if (picked.length < collageMin) return showSnack(context, l.collageTooFew);
  await openCollage(context, picked);
}

Future<void> openCollage(BuildContext context, List<String> paths) {
  if (paths.length > collageMax) showSnack(context, context.l10n.collageTooMany(collageMax));
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => CollagePage(paths: paths.take(collageMax).toList())));
}

const collageExts = {'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif', 'avif', 'bmp'};
const _backs = [Color(0xFFFFFFFF), Color(0xFF000000), Color(0xFFF3E9DC), Color(0xFF6CB4FF), Color(0xFFF9A8D4)];

/// Várias fotos numa só: modelos, bordas, trocar de lugar e ajustar cada uma.
class CollagePage extends StatefulWidget {
  const CollagePage({super.key, required this.paths});
  final List<String> paths;

  @override
  State<CollagePage> createState() => _CollagePageState();
}

class _CollagePageState extends State<CollagePage> with PhotoWork {
  late final _photos = [for (final p in widget.paths) CollagePhoto(p)];
  final _images = <String, ui.Image?>{};
  final _broken = <String>{};
  var _model = 0;
  var _shape = CollageShape.square;
  double _free = 1, _gap = .5, _round = .5;
  Color _back = _backs.first;
  int? _selected, _held;
  Offset _finger = Offset.zero, _down = Offset.zero;
  double _zoomStart = 1;

  @visibleForTesting
  List<CollagePhoto> get photos => _photos;

  CollageModel get _cells => collageModels[_photos.length]![_model];
  double get _ratio => _shape.ratio ?? _free;

  @override
  void initState() {
    super.initState();
    for (final p in widget.paths) {
      _open(p);
    }
  }

  @override
  void dispose() {
    for (final i in _images.values) {
      i?.dispose();
    }
    super.dispose();
  }

  Future<void> _open(String path) async {
    if (_images.containsKey(path)) return;
    _images[path] = null;
    try {
      final image = await decodePhoto(path, 1100);
      if (!mounted || !_photos.any((p) => p.path == path)) return image.dispose();
      setState(() => _images[path] = image);
      if (_shape == CollageShape.free) _fitFree();
    } on Object {
      if (mounted) setState(() => _broken.add(path));
    }
  }

  void _fitFree() => _free = bestRatio(_cells, [
    for (final p in _photos)
      if (_images[p.path] case final i?) i.width / i.height else 1.0,
  ]);

  /// Bordas e cantos numa montagem de [side] pontos no lado menor.
  double _gapFor(double side) => side * .05 * _gap;
  double _roundFor(double side) => side * .06 * _round;

  void _paint(ui.Canvas c, Size size, {List<ui.Image?>? images}) => paintCollage(
    c,
    size,
    model: _cells,
    photos: _photos,
    images: images ?? [for (final p in _photos) _images[p.path]],
    gap: _gapFor(size.shortestSide),
    radius: _roundFor(size.shortestSide),
    back: _back,
  );

  int? _at(Offset p, Size size) {
    final i = collageCells(_cells, size, _gapFor(size.shortestSide)).indexWhere((r) => r.contains(p));
    return i < 0 ? null : i;
  }

  Size _sizeOf(int i) {
    final image = _images[_photos[i].path]!;
    return Size(image.width.toDouble(), image.height.toDouble());
  }

  void _reset() => setState(() {
    for (final p in _photos) {
      p.reset();
    }
    _selected = null;
    _gap = _round = .5;
    _back = _backs.first;
    if (_shape == CollageShape.free) _fitFree();
  });

  Future<void> _add() async {
    final l = context.l10n;
    final picked = await pickFiles(context, FileKind.image, multiple: true, exts: collageExts, title: l.collagePick);
    if (picked == null || picked.isEmpty || !mounted) return;
    final room = collageMax - _photos.length;
    if (picked.length > room) showSnack(context, l.collageTooMany(collageMax));
    setState(() {
      _photos.addAll([for (final p in picked.take(room)) CollagePhoto(p)]);
      _model = 0;
      _selected = null;
    });
    picked.take(room).forEach(_open);
  }

  Future<void> _swapPhoto(int i) async {
    final picked = await pickFiles(context, FileKind.image, exts: collageExts);
    if (picked == null || picked.isEmpty || !mounted) return;
    final old = _photos[i].path;
    setState(() => _photos[i] = CollagePhoto(picked.first));
    _forget(old);
    await _open(picked.first);
  }

  void _forget(String path) {
    if (_photos.any((p) => p.path == path)) return; // a mesma foto em outra janela
    _images.remove(path)?.dispose();
    _broken.remove(path);
  }

  void _remove(int i) => setState(() {
    final old = _photos.removeAt(i).path;
    _model = 0;
    _selected = null;
    _forget(old);
  });

  Future<void> _export({required bool share}) => doing(() async {
    const longest = 2560.0;
    final size = _ratio >= 1 ? Size(longest, longest / _ratio) : Size(longest * _ratio, longest);
    final w = size.width.round(), h = size.height.round();
    final name = '${context.l10n.collageName(_stamp())}.jpg';
    final cells = collageCells(_cells, size, _gapFor(size.shortestSide));
    final images = <ui.Image?>[];
    try {
      for (final (i, p) in _photos.indexed) {
        // Cada foto é aberta só no tamanho em que vai aparecer.
        final shown = _images[p.path];
        if (shown == null) {
          images.add(null);
          continue;
        }
        final seen = p.source(_sizeOf(i), cells[i].size);
        final side = max(shown.width, shown.height) * cells[i].width / seen.width;
        images.add(await decodePhoto(p.path, side.ceil().clamp(64, 4096)));
      }
      final out = await renderImage(w, h, (c, all) => _paint(c, all.size, images: images));
      final bytes = await encodeJpeg(out, quality: 93);
      out.dispose();
      share ? await sharePhoto(bytes, name) : await savePhoto(bytes, _photos.first.path, name);
    } finally {
      for (final i in images) {
        i?.dispose();
      }
    }
  });

  static String _stamp() {
    final n = DateTime.now();
    String two(int v) => '$v'.padLeft(2, '0');
    return '${n.year}-${two(n.month)}-${two(n.day)} ${two(n.hour)}h${two(n.minute)}';
  }

  Widget _stage() => AspectRatio(
    aspectRatio: _ratio,
    child: LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest, scheme = Theme.of(context).colorScheme, l = context.l10n;
        final cells = collageCells(_cells, size, _gapFor(size.shortestSide));
        return Listener(
          // O gesto só começa depois de andar um pouco; a foto arrastada é a que estava sob o dedo no toque.
          onPointerDown: (e) => _down = e.localPosition,
          child: GestureDetector(
            onTapUp: (d) {
              final i = _at(d.localPosition, size);
              setState(() => _selected = i == _selected ? null : i);
            },
            onScaleStart: (d) {
              final i = _at(d.pointerCount > 1 ? d.localFocalPoint : _down, size);
              _finger = d.localFocalPoint;
              if (i == null || _images[_photos[i].path] == null) return;
              // Dois dedos, ou a foto escolhida: ajusta dentro da janela. Senão, troca de lugar.
              if (d.pointerCount > 1) _selected = i;
              _zoomStart = _photos[i].zoom;
              setState(() => _held = i == _selected ? null : i);
            },
            onScaleUpdate: (d) {
              setState(() {
                _finger = d.localFocalPoint;
                final i = _selected;
                if (d.pointerCount > 1) _held = null;
                if (_held != null || i == null || _images[_photos[i].path] == null) return;
                final p = _photos[i];
                if (d.pointerCount > 1) p.zoom = (_zoomStart * d.scale).clamp(1, 6);
                p.pan(d.focalPointDelta, _sizeOf(i), cells[i].size);
              });
            },
            onScaleEnd: (_) => setState(() {
              final from = _held, to = _at(_finger, size);
              _held = null;
              if (from == null || to == null || from == to) return;
              final p = _photos[from];
              _photos[from] = _photos[to]..reset();
              _photos[to] = p..reset();
            }),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _CollagePainter(_paint)),
                for (final (i, r) in cells.indexed)
                  Positioned.fromRect(
                    rect: r,
                    child: Semantics(
                      label: l.collagePhotoOf(i + 1, _photos.length),
                      image: true,
                      selected: i == _selected,
                      onTap: () => setState(() => _selected = i == _selected ? null : i),
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(_roundFor(size.shortestSide)),
                            color: i == _held ? scheme.surface.withValues(alpha: .6) : null,
                            border: i == _selected || _held != null && i != _held && r.contains(_finger)
                                ? Border.all(color: scheme.primary, width: 3)
                                : null,
                          ),
                          child: _broken.contains(_photos[i].path)
                              ? const Center(child: LineIcon(Icons.broken_image_rounded, color: Colors.grey))
                              : null,
                        ),
                      ),
                    ),
                  ),
                if (_held case final h? when h < _photos.length)
                  Positioned(
                    left: _finger.dx - 44,
                    top: _finger.dy - 44,
                    child: IgnorePointer(
                      child: Container(
                        width: 88,
                        height: 88,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 12)],
                        ),
                        child: RawImage(image: _images[_photos[h].path], fit: BoxFit.cover),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _models() {
    final scheme = Theme.of(context).colorScheme, all = collageModels[_photos.length]!;
    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: all.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => Semantics(
          label: context.l10n.collageModelN(i + 1),
          button: true,
          selected: i == _model,
          child: Material(
            color: i == _model ? scheme.primary.withValues(alpha: .16) : scheme.surfaceContainerHigh,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: i == _model ? scheme.primary : Colors.transparent, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() {
                _model = i;
                for (final p in _photos) {
                  p.reset();
                }
                if (_shape == CollageShape.free) _fitFree();
              }),
              child: SizedBox.square(
                dimension: 58,
                child: CustomPaint(painter: _ModelPainter(all[i], scheme.onSurfaceVariant)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// O que fazer com a foto escolhida ou, sem nenhuma, a dica de uso.
  Widget _tools(AppLocalizations l) {
    final i = _selected;
    Widget chip(IconData icon, String text, VoidCallback onTap) =>
        ActionChip(avatar: LineIcon(icon, size: 18), label: Text(text), onPressed: onTap);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: i == null
          ? [
              Text(
                l.collageHint,
                style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              if (_photos.length < collageMax) chip(Icons.add_rounded, l.collageAdd, _add),
            ]
          : [
              chip(Icons.photo_rounded, l.collageChange, () => _swapPhoto(i)),
              if (_photos.length > collageMin) chip(Icons.delete_outline_rounded, l.greenRemove, () => _remove(i)),
              Text(
                l.collageAdjustHint,
                style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, wide = MediaQuery.sizeOf(context).width >= 760;
    final ready = !busy && _photos.any((p) => _images[p.path] != null);
    final stage = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Center(
        child: ClipRRect(borderRadius: BorderRadius.circular(10), child: _stage()),
      ),
    );
    final controls = ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      children: [
        _tools(l),
        const SizedBox(height: 14),
        PhotoSection(l.collageModel, child: _models()),
        const SizedBox(height: 18),
        PhotoSection(
          l.collageFormat,
          child: PhotoSegments<CollageShape>(
            values: {
              CollageShape.square: l.collageSquare,
              CollageShape.status: l.collageStatus,
              CollageShape.free: l.collageFree,
            },
            value: _shape,
            onChanged: (v) => setState(() {
              _shape = v;
              if (v == CollageShape.free) _fitFree();
            }),
          ),
        ),
        if (_shape == CollageShape.free)
          _slider(l.collageProportion, (log(_free) / ln2 + 1) / 2, (v) => _free = pow(2, v * 2 - 1).toDouble()),
        const SizedBox(height: 18),
        PhotoSection(
          l.collageBorders,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _slider(l.collageGap, _gap, (v) => _gap = v),
              _slider(l.collageRound, _round, (v) => _round = v),
              Wrap(
                children: [
                  for (final (i, c) in _backs.indexed)
                    ColorDot(
                      color: c,
                      label: [l.greenWhite, l.greenBlack, l.colorCream, l.colorBlue, l.colorPink][i],
                      selected: c == _back,
                      onTap: () => setState(() => _back = c),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
    final buttons = ShrinkButtons(
      onShare: ready ? () => _export(share: true) : null,
      onSave: ready ? () => _export(share: false) : null,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l.collageTitle),
        actions: [IconButton(tooltip: l.collageReset, icon: const LineIcon(Icons.refresh_rounded), onPressed: _reset)],
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (wide)
              Row(
                children: [
                  Expanded(child: stage),
                  SizedBox(
                    width: 380,
                    child: Column(
                      children: [
                        Expanded(child: controls),
                        buttons,
                      ],
                    ),
                  ),
                ],
              )
            else
              Column(
                children: [
                  Expanded(flex: 11, child: stage),
                  Expanded(flex: 10, child: controls),
                  buttons,
                ],
              ),
            if (busy) PhotoBusy(label: l.photoAiWorking),
          ],
        ),
      ),
    );
  }

  Widget _slider(String label, double value, void Function(double) set) => Row(
    children: [
      SizedBox(width: 84, child: Text(label, style: const TextStyle(fontSize: 13))),
      Expanded(
        child: Slider(
          value: value.clamp(0, 1),
          semanticFormatterCallback: (v) => '$label ${(v * 100).round()}%',
          onChanged: (v) => setState(() => set(v)),
        ),
      ),
    ],
  );
}

class _CollagePainter extends CustomPainter {
  const _CollagePainter(this.draw);
  final void Function(Canvas, Size) draw;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(_CollagePainter old) => true;
}

class _ModelPainter extends CustomPainter {
  const _ModelPainter(this.model, this.color);
  final CollageModel model;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).deflate(6);
    canvas.translate(box.left, box.top);
    for (final r in collageCells(model, box.size, 2.5)) {
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2.5)), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_ModelPainter old) => old.model != model || old.color != color;
}
