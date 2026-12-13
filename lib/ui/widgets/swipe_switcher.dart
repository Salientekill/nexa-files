import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Arrastar para os lados troca de tela, com a próxima grudada no dedo; soltar no começo desiste. O que já rola
/// na horizontal dentro de [child] fica com o gesto.
///
/// A troca acontece logo no início do arraste: a tela antiga segue como imagem e [child] já é a nova.
class SwipeSwitcher extends StatefulWidget {
  const SwipeSwitcher({super.key, required this.onSwipe, required this.child});

  /// Troca para a próxima (1) ou a anterior (-1) e devolve como desfazer; null = não há para onde ir.
  final VoidCallback? Function(int direction) onSwipe;
  final Widget child;

  @override
  State<SwipeSwitcher> createState() => _SwipeSwitcherState();
}

class _SwipeSwitcherState extends State<SwipeSwitcher> with SingleTickerProviderStateMixin {
  static const _minFling = 350.0; // dp/s
  static const _edge = .15; // quanto a tela cede quando não há vizinha

  final _page = GlobalKey();
  late final _shift = AnimationController.unbounded(vsync: this, value: 0); // deslocamento em dp
  ui.Image? _old;
  VoidCallback? _undo;
  var _direction = 0; // 0 = sem arraste em curso
  var _drag = 0.0;

  double get _width => context.size!.width;

  @override
  void dispose() {
    _shift.dispose();
    _old?.dispose();
    super.dispose();
  }

  void _update(double dx) {
    if (_drag == 0) _finish(); // novo arraste com o anterior ainda assentando
    _drag += dx;
    if (_direction == 0 && _drag != 0) {
      final direction = _drag < 0 ? 1 : -1;
      final boundary = _page.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = boundary.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
      final undo = widget.onSwipe(direction);
      setState(() {
        _direction = direction;
        _undo = undo;
        undo == null ? image.dispose() : _old = image;
      });
    }
    _shift.value = _old == null
        ? _drag * _edge
        : _direction > 0
        ? _drag.clamp(-_width, 0)
        : _drag.clamp(0, _width);
  }

  void _end(double velocity) {
    final along = -_direction * velocity; // positiva = continua no sentido da troca
    final commit = _old != null && (along > _minFling || along > -_minFling && _shift.value.abs() > _width * .4);
    _drag = 0;
    if (commit) _undo = null;
    _shift
        .animateTo(
          commit ? -_direction * _width : 0,
          duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 220),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(_finish);
  }

  void _finish() {
    if (!mounted || _direction == 0) return;
    _undo?.call();
    setState(() {
      _old?.dispose();
      _old = _undo = null;
      _direction = 0;
    });
    _shift.value = 0;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    supportedDevices: const {ui.PointerDeviceKind.touch, ui.PointerDeviceKind.stylus},
    onHorizontalDragUpdate: (d) => _update(d.delta.dx),
    onHorizontalDragEnd: (d) => _end(d.primaryVelocity ?? 0),
    child: ClipRect(
      child: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: _shift,
          builder: (_, child) => Stack(
            fit: StackFit.expand,
            children: [
              Transform.translate(
                offset: Offset(_shift.value + (_old == null ? 0 : _direction * box.maxWidth), 0),
                child: child,
              ),
              if (_old != null)
                Transform.translate(
                  offset: Offset(_shift.value, 0),
                  child: RawImage(image: _old, fit: BoxFit.fill),
                ),
            ],
          ),
          child: RepaintBoundary(key: _page, child: widget.child),
        ),
      ),
    ),
  );
}
