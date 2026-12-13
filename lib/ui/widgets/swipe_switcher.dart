import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';

/// Arrastar para os lados troca de tela. O que já rola na horizontal dentro de [child] fica com o gesto.
class SwipeSwitcher extends StatefulWidget {
  const SwipeSwitcher({super.key, required this.onSwipe, required this.child});

  /// Recebe 1 (próxima) ou -1 (anterior); false = não há para onde ir.
  final bool Function(int direction) onSwipe;
  final Widget child;

  @override
  State<SwipeSwitcher> createState() => _SwipeSwitcherState();
}

class _SwipeSwitcherState extends State<SwipeSwitcher> with SingleTickerProviderStateMixin {
  static const _minFling = 350.0; // dp/s
  static const _follow = .35; // quanto o conteúdo acompanha o dedo

  /// Deslocamento do conteúdo, em dp.
  late final _shift = AnimationController.unbounded(vsync: this, value: 0);
  var _drag = 0.0;

  @override
  void dispose() {
    _shift.dispose();
    super.dispose();
  }

  void _end(double velocity) {
    final width = context.size?.width ?? 400;
    final fling = velocity.abs() > _minFling && velocity.sign == _drag.sign;
    final direction = fling || _drag.abs() > width * .35 ? -_drag.sign.toInt() : 0;
    _drag = 0;
    final animate = !MediaQuery.of(context).disableAnimations;
    // A tela nova entra vindo do lado para onde se arrastou.
    if (direction != 0 && widget.onSwipe(direction)) _shift.value = direction * width * .2;
    animate
        ? _shift.animateTo(0, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic)
        : _shift.value = 0;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    supportedDevices: const {PointerDeviceKind.touch, PointerDeviceKind.stylus},
    onHorizontalDragUpdate: (d) {
      _drag += d.delta.dx;
      _shift.value = _drag * _follow;
    },
    onHorizontalDragEnd: (d) => _end(d.primaryVelocity ?? 0),
    onHorizontalDragCancel: () => _end(0),
    child: ClipRect(
      child: AnimatedBuilder(
        animation: _shift,
        builder: (_, child) => Transform.translate(offset: Offset(_shift.value, 0), child: child),
        child: widget.child,
      ),
    ),
  );
}
