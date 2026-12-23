import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/scan/scan_session.dart';
import '../../core/scan/sheet_detect.dart';
import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';

/// Ajusta os cantos de [page] à mão e refaz a página.
Future<void> editCorners(BuildContext context, ScanSession session, ScanPage page) async {
  final r = await Navigator.of(context).push<(Quad, int)>(MaterialPageRoute(builder: (_) => CornersPage(page: page)));
  if (r == null) return;
  page
    ..quad = r.$1
    ..turns = r.$2;
  await session.update(page);
}

class CornersPage extends StatefulWidget {
  const CornersPage({super.key, required this.page});
  final ScanPage page;

  @override
  State<CornersPage> createState() => _CornersPageState();
}

class _CornersPageState extends State<CornersPage> {
  late Quad _quad = widget.page.quad;
  late int _turns = widget.page.turns;
  ui.Image? _photo;

  /// Ponto sendo arrastado: 0 a 3 = cantos; 4 a 7 = meio do lado que começa no canto n - 4.
  int? _held;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromFilePath(widget.page.photo),
      getTargetSize: (w, h) {
        final k = min(1.0, 1800 / max(w, h));
        return ui.TargetImageSize(width: (w * k).round(), height: (h * k).round());
      },
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    if (!mounted) return image.dispose();
    setState(() => _photo = image);
  }

  @override
  void dispose() {
    _photo?.dispose();
    super.dispose();
  }

  void _down(Offset at, Size size) {
    var best = 56.0;
    int? held;
    for (final (i, p) in handles(_quad).indexed) {
      // O canto ganha do meio do lado quando os dois estão perto.
      final d = (Offset(p.x * size.width, p.y * size.height) - at).distance + (i > 3 ? 12 : 0);
      if (d < best) {
        best = d;
        held = i;
      }
    }
    setState(() => _held = held);
  }

  void _drag(Offset delta, Size size) {
    final held = _held;
    if (held == null) return;
    final by = Point(delta.dx / size.width, delta.dy / size.height);
    final moving = held < 4 ? {held} : {held - 4, (held - 3) % 4};
    final next = [
      for (final (i, p) in _quad.indexed)
        moving.contains(i) ? Point((p.x + by.x).clamp(0.0, 1.0), (p.y + by.y).clamp(0.0, 1.0)) : p,
    ];
    if (usableQuad(next)) setState(() => _quad = next);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    final photo = _photo, found = widget.page.found;
    final whole = identical(_quad, fullQuad) && found != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.scanAdjust),
        actions: [
          IconButton(
            tooltip: l.scanRotate,
            onPressed: () => setState(() => _turns = (_turns + 1) % 4),
            icon: const LineIcon(Icons.rotate_right_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: photo == null
                  ? const Center(child: CircularProgressIndicator())
                  : Padding(
                      padding: const EdgeInsets.all(20), // folga para o dedo pegar o canto na borda da foto
                      child: Center(
                        child: RotatedBox(
                          quarterTurns: _turns,
                          child: AspectRatio(
                            aspectRatio: photo.width / photo.height,
                            child: LayoutBuilder(
                              builder: (_, box) => GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onPanDown: (d) => _down(d.localPosition, box.biggest),
                                onPanUpdate: (d) => _drag(d.delta, box.biggest),
                                onPanEnd: (_) => setState(() => _held = null),
                                onPanCancel: () => setState(() => _held = null),
                                child: CustomPaint(
                                  size: box.biggest,
                                  painter: _CornersPainter(photo, _quad, _held, _turns, scheme.primary),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      onPressed: () => setState(() => _quad = whole ? found : fullQuad),
                      child: Text(whole ? l.scanDetected : l.scanWhole, textAlign: TextAlign.center),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      onPressed: () => Navigator.pop(context, (_quad, _turns)),
                      icon: const LineIcon(Icons.check_rounded, size: 20),
                      label: Text(l.scanDone),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Os 4 cantos e os 4 meios de lado.
List<Point<double>> handles(Quad q) => [...q, for (var i = 0; i < 4; i++) (q[i] + q[(i + 1) % 4]) * .5];

class _CornersPainter extends CustomPainter {
  const _CornersPainter(this.photo, this.quad, this.held, this.turns, this.color);
  final ui.Image photo;
  final Quad quad;
  final int? held;
  final int turns;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    Offset at(Point<double> p) => Offset(p.x * size.width, p.y * size.height);
    final sheet = Path()..addPolygon([for (final p in quad) at(p)], true);
    void drawPhoto() => canvas.drawImageRect(
      photo,
      Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    void drawEdge(double width) => canvas.drawPath(
      sheet,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = width,
    );
    drawPhoto();
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addPath(sheet, Offset.zero),
      Paint()..color = Colors.black54,
    );
    drawEdge(2.5);
    final all = handles(quad);
    for (final (i, p) in all.indexed) {
      if (i == held) continue; // o canto na mão fica livre para ver
      final r = i < 4 ? 11.0 : 7.0;
      canvas
        ..drawCircle(at(p), r + 2.5, Paint()..color = Colors.white)
        ..drawCircle(at(p), r, Paint()..color = color);
    }
    final h = held;
    if (h == null) return;
    // Lupa: acima do dedo como a pessoa vê, dentro da foto.
    const r = 56.0, zoom = 2.5;
    final focus = at(all[h]);
    final up = switch (turns % 4) {
      1 => const Offset(-1, 0),
      2 => const Offset(0, 1),
      3 => const Offset(1, 0),
      _ => const Offset(0, -1),
    };
    var c = focus + up * 110;
    final room = Rect.fromLTRB(r, r, max(r, size.width - r), max(r, size.height - r));
    if (!room.inflate(1).contains(c)) {
      c = Offset(c.dx.clamp(room.left, room.right), c.dy.clamp(room.top, room.bottom));
      if ((c - focus).distance < r + 30) c = focus - up * 110; // sem espaço em cima: vai para baixo
      c = Offset(c.dx.clamp(room.left, room.right), c.dy.clamp(room.top, room.bottom));
    }
    canvas
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)))
      ..drawColor(Colors.black, BlendMode.src)
      ..translate(c.dx, c.dy)
      ..scale(zoom)
      ..translate(-focus.dx, -focus.dy);
    drawPhoto();
    drawEdge(1);
    canvas
      ..restore()
      ..drawCircle(
        c,
        r,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    final cross = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.5;
    canvas
      ..drawLine(c - const Offset(9, 0), c + const Offset(9, 0), cross)
      ..drawLine(c - const Offset(0, 9), c + const Offset(0, 9), cross);
  }

  @override
  bool shouldRepaint(_CornersPainter o) =>
      o.quad != quad || o.held != held || o.turns != turns || o.photo != photo || o.color != color;
}
