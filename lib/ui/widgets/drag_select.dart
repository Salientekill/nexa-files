import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Seleção arrastando: segurar um item e deslizar marca tudo até o dedo; voltar desmarca o que passou. Perto das
/// bordas a lista rola sozinha. Segurar um item já marcado faz o contrário: desmarca no caminho.
///
/// Envolve a lista ou grade; cada item vai dentro de um [DragSelectItem].
class DragSelect<T> extends StatefulWidget {
  const DragSelect({
    super.key,
    required this.selected,
    required this.keyAt,
    required this.onChanged,
    this.skip,
    this.onDragging,
    this.bottomInset = 0,
    required this.child,
  });

  /// O que está marcado agora.
  final Set<T> selected;

  /// A chave do item na posição pedida, ou null se ela não existe.
  final T? Function(int index) keyAt;

  /// Recebe a seleção nova inteira.
  final ValueChanged<Set<T>> onChanged;

  /// Itens que o arrasto não marca ao passar por cima (o próprio item segurado sempre vale).
  final bool Function(int index)? skip;

  /// O dedo começou (true) ou terminou (false): quem muda de altura com a seleção espera o fim.
  final ValueChanged<bool>? onDragging;

  /// Quanto da base fica coberto por uma barra flutuante: a rolagem começa acima dela.
  final double bottomInset;
  final Widget child;

  @override
  State<DragSelect<T>> createState() => _DragSelectState<T>();
}

abstract class _DragSelectHost<W extends StatefulWidget> extends State<W> {
  final _items = <_DragSelectItemState>{};
  void _start(_DragSelectItemState item);
}

class _DragSelectState<T> extends _DragSelectHost<DragSelect<T>> with SingleTickerProviderStateMixin {
  static const _edge = 72.0; // faixa que rola
  static const _maxSpeed = 1100.0; // px/s, com o dedo na borda

  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  int? _pointer;
  Offset _at = Offset.zero, _downAt = Offset.zero;

  // Arrasto em andamento
  ScrollPosition? _scroll;
  int? _from;
  int _to = 0;
  T? _fromKey;
  bool _adding = true, _moved = false;
  Set<T> _base = const {};

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent e) {
    if (_from != null) return; // um segundo dedo não toma o lugar do primeiro
    _pointer = e.pointer;
    _at = _downAt = e.localPosition;
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    _at = e.localPosition;
    if (_from == null) return;
    if (!_moved && (_at - _downAt).distance < kTouchSlop) return; // tremida do dedo parado
    _moved = true;
    _follow();
    if (_speed != 0 && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _finish();
  }

  void _finish() {
    if (_from == null) return;
    _ticker.stop();
    _from = null;
    _scroll = null;
    _base = const {};
    widget.onDragging?.call(false);
  }

  @override
  void _start(_DragSelectItemState item) {
    final index = item.widget.index, key = widget.keyAt(index);
    if (key == null || _from != null) return;
    _base = {...widget.selected};
    _adding = !_base.contains(key);
    // Sem dedo na tela (leitor de tela): só marca ou desmarca este.
    if (_pointer == null) return widget.onChanged(_adding ? (_base..add(key)) : (_base..remove(key)));
    _from = _to = index;
    _fromKey = key;
    _moved = false;
    _scroll = Scrollable.maybeOf(item.context)?.position;
    widget.onDragging?.call(true);
    _apply();
  }

  void _apply() {
    final from = _from!, next = {..._base};
    final (a, b) = from <= _to ? (from, _to) : (_to, from);
    for (var i = a; i <= b; i++) {
      final key = widget.keyAt(i);
      if (key == null || (i != from && (widget.skip?.call(i) ?? false))) continue;
      _adding ? next.add(key) : next.remove(key);
    }
    widget.onChanged(next);
  }

  /// Leva a ponta da seleção para o item sob o dedo.
  void _follow() {
    // A pasta mudou no meio (arquivo que chegou ou saiu): as posições já não valem.
    if (widget.keyAt(_from!) != _fromKey) return _finish();
    final to = _indexAt(_at);
    if (to == null || to == _to) return;
    _to = to;
    HapticFeedback.selectionClick();
    _apply();
  }

  /// O item sob [p] ou, num espaço vazio, o último antes dele na ordem de leitura.
  int? _indexAt(Offset p) {
    final box = context.findRenderObject()! as RenderBox;
    final y = p.dy.clamp(0.0, box.size.height);
    final rects = <(int, Rect)>[];
    var left = double.infinity;
    for (final item in _items) {
      final r = item.rectIn(box);
      if (r == null || r.bottom <= 0 || r.top >= box.size.height) continue;
      rects.add((item.widget.index, r));
      if (r.left < left) left = r.left;
    }
    if (rects.isEmpty) return null;
    final x = p.dx < left ? left : p.dx;
    int? best;
    var first = rects.first.$1;
    for (final (i, r) in rects) {
      if (i < first) first = i;
      if (r.top <= y && (r.bottom <= y || r.left <= x) && (best == null || i > best)) best = i;
    }
    return best ?? first;
  }

  /// px/s: negativo sobe, positivo desce, 0 fora das bordas.
  double get _speed {
    final height = (context.findRenderObject()! as RenderBox).size.height - widget.bottomInset;
    final edge = _edge.clamp(0.0, height / 4);
    if (_at.dy < edge) return -_maxSpeed * ((edge - _at.dy) / edge).clamp(0.0, 1.0);
    if (_at.dy > height - edge) return _maxSpeed * ((_at.dy - height + edge) / edge).clamp(0.0, 1.0);
    return 0;
  }

  void _tick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    final scroll = _scroll, speed = _speed;
    if (_from == null || scroll == null || speed == 0) return _ticker.stop();
    final to = (scroll.pixels + speed * dt).clamp(scroll.minScrollExtent, scroll.maxScrollExtent);
    if (to != scroll.pixels) scroll.jumpTo(to);
    _follow();
  }

  @override
  Widget build(BuildContext context) => _DragSelectScope(
    host: this,
    child: Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: widget.child,
    ),
  );
}

class _DragSelectScope extends InheritedWidget {
  const _DragSelectScope({required this.host, required super.child});
  final _DragSelectHost host;

  @override
  bool updateShouldNotify(_DragSelectScope old) => host != old.host;
}

/// Um item de [DragSelect]. O [builder] recebe o que chamar no toque longo.
class DragSelectItem extends StatefulWidget {
  const DragSelectItem({super.key, required this.index, required this.builder});
  final int index;
  final Widget Function(BuildContext context, VoidCallback onLongPress) builder;

  @override
  State<DragSelectItem> createState() => _DragSelectItemState();
}

class _DragSelectItemState extends State<DragSelectItem> {
  _DragSelectHost? _host;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final host = context.dependOnInheritedWidgetOfExactType<_DragSelectScope>()!.host;
    if (host == _host) return;
    _host?._items.remove(this);
    _host = host.._items.add(this);
  }

  @override
  void dispose() {
    _host?._items.remove(this);
    super.dispose();
  }

  /// Onde está dentro de [box]; null se não está na tela (guardado pela lista, fora do layout).
  Rect? rectIn(RenderBox box) {
    final me = context.findRenderObject();
    if (me is! RenderBox || !me.attached || !me.hasSize) return null;
    final m = me.getTransformTo(box);
    if (m.determinant() == 0) return null;
    final r = MatrixUtils.transformRect(m, Offset.zero & me.size);
    return r.isFinite && !r.isEmpty ? r : null;
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, () => _host!._start(this));
}
