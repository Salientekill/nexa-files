import 'package:flutter/widgets.dart';

import '../../core/ink.dart';

class _PathSink implements OutlineSink {
  final path = Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) =>
      path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void close() => path.close();
}

Path inkPath(Ink ink) {
  final sink = _PathSink();
  ink.outline(sink);
  return sink.path;
}

/// A assinatura na largura disponível, na proporção dela.
class InkView extends StatefulWidget {
  const InkView({super.key, required this.ink, required this.color});
  final Ink ink;
  final int color; // 0xRRGGBB

  @override
  State<InkView> createState() => _InkViewState();
}

class _InkViewState extends State<InkView> {
  late Path _path = inkPath(widget.ink);

  @override
  void didUpdateWidget(InkView old) {
    super.didUpdateWidget(old);
    if (!identical(old.ink, widget.ink)) _path = inkPath(widget.ink);
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1 / widget.ink.height,
    child: CustomPaint(painter: _InkPainter(_path, Color(0xFF000000 | widget.color))),
  );
}

class _InkPainter extends CustomPainter {
  const _InkPainter(this.path, this.color);
  final Path path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..scale(size.width)
    ..drawPath(path, Paint()..color = color);

  @override
  bool shouldRepaint(_InkPainter old) => old.path != path || old.color != color;
}
