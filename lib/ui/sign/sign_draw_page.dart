import 'package:material_ui/material_ui.dart' hide Ink;

import '../../core/ink.dart';
import '../../core/saved_inks.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';
import 'ink_view.dart';

/// Preto e o azul de caneta.
const inkColors = [0x111111, 0x1B3FA8];

/// Desenha uma assinatura ou rubrica. Null = desistiu.
Future<({Ink ink, int color, bool initials})?> drawSignature(BuildContext context) =>
    Navigator.of(context)
        .push<({Ink ink, int color, bool initials})>(MaterialPageRoute(builder: (_) => const SignDrawPage()));

class SignDrawPage extends StatefulWidget {
  const SignDrawPage({super.key});

  @override
  State<SignDrawPage> createState() => _SignDrawPageState();
}

class _SignDrawPageState extends State<SignDrawPage> {
  static const _pen = 3.6;

  final _strokes = <List<RawPoint>>[];
  final _repaint = ValueNotifier(0);
  int _color = inkColors.last;
  bool _keep = true, _initials = false;
  int? _pointer;
  double _width = 0;

  @override
  void dispose() {
    _repaint.dispose();
    super.dispose();
  }

  RawPoint _point(PointerEvent e) =>
      (x: e.localPosition.dx, y: e.localPosition.dy, t: e.timeStamp.inMicroseconds / 1000);

  void _down(PointerDownEvent e) {
    if (_pointer != null) return; // a palma da mão não risca
    _pointer = e.pointer;
    _strokes.add([_point(e)]);
    if (_strokes.length == 1) setState(() {}); // liga os botões
    _repaint.value++;
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    _strokes.last.add(_point(e));
    _repaint.value++;
  }

  void _up(PointerEvent e) {
    if (e.pointer == _pointer) _pointer = null;
  }

  /// Virou o celular: o que já foi riscado acompanha a largura.
  void _fit(double width) {
    if (_width > 0 && width != _width) {
      final k = width / _width;
      for (final s in _strokes) {
        for (var i = 0; i < s.length; i++) {
          s[i] = (x: s[i].x * k, y: s[i].y * k, t: s[i].t);
        }
      }
    }
    _width = width;
  }

  Future<void> _use() async {
    final ink = Ink.fromRaw(_strokes, pen: _pen);
    if (ink == null) return;
    final nav = Navigator.of(context);
    if (_keep) {
      try {
        await SavedInks.instance.add(ink, initials: _initials, color: _color);
      } on Object catch (e) {
        // Sem o cofre dá para assinar do mesmo jeito; só não fica guardada.
        if (mounted) showSnack(context, context.l10n.signKeepFailed(describeError(e)));
      }
    }
    nav.pop((ink: ink, color: _color, initials: _initials));
  }

  void _undo() => setState(_strokes.removeLast);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, empty = _strokes.isEmpty;
    final wide = MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    final buttons = [
      Expanded(
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: empty ? null : () => setState(_strokes.clear),
          child: Text(l.signClear),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: empty ? null : _use,
          child: Text(l.signUse),
        ),
      ),
    ];
    final options = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: Text(l.signInkColor)),
            for (final (i, c) in inkColors.indexed)
              _ColorDot(
                color: c,
                label: i == 0 ? l.signBlack : l.signBlue,
                selected: c == _color,
                onTap: () => setState(() => _color = c),
              ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.signKeep),
          subtitle: Text(l.signKeepHint),
          value: _keep,
          onChanged: (v) => setState(() => _keep = v),
        ),
        if (_keep)
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(l.signSignature)),
                ButtonSegment(value: true, label: Text(l.signInitials)),
              ],
              selected: {_initials},
              onSelectionChanged: (v) => setState(() => _initials = v.first),
            ),
          ),
      ],
    );
    final canvas = LayoutBuilder(
      builder: (context, box) {
        _fit(box.maxWidth);
        return Semantics(
          label: l.signHere,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _down,
            onPointerMove: _move,
            onPointerUp: _up,
            onPointerCancel: _up,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: CustomPaint(
                  size: box.biggest,
                  painter: _CanvasPainter(_strokes, Color(0xFF000000 | _color), _pen, l.signHere, _repaint),
                ),
              ),
            ),
          ),
        );
      },
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l.signNew),
        actions: [
          IconButton(tooltip: l.viewerUndo, onPressed: empty ? null : _undo, icon: const LineIcon(Icons.undo_rounded)),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: wide
              ? Row(
                  children: [
                    Expanded(child: canvas),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 280,
                      child: Column(
                        children: [
                          Expanded(child: SingleChildScrollView(child: options)),
                          const SizedBox(height: 8),
                          Row(children: buttons),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Expanded(child: canvas),
                    const SizedBox(height: 12),
                    options,
                    const SizedBox(height: 16),
                    Row(children: buttons),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, required this.label, required this.selected, required this.onTap});
  final int color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Color(0xFF000000 | color),
                shape: BoxShape.circle,
                border: Border.all(color: selected ? scheme.primary : scheme.outline, width: selected ? 3 : 1.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter(this.strokes, this.color, this.pen, this.hint, Listenable repaint) : super(repaint: repaint);
  final List<List<RawPoint>> strokes;
  final Color color;
  final double pen;
  final String hint;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFFFFFFFF), BlendMode.src);
    final y = size.height * .72;
    canvas.drawLine(
      Offset(24, y),
      Offset(size.width - 24, y),
      Paint()
        ..color = const Color(0xFFCCCCCC)
        ..strokeWidth = 2,
    );
    final text = TextPainter(
      text: TextSpan(
        text: hint,
        style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: Color(0xFF6B6B6B)),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(minWidth: size.width - 48, maxWidth: size.width - 48);
    text
      ..paint(canvas, Offset(24, y + 10))
      ..dispose();
    canvas.drawPath(inkPath(Ink.live(strokes, pen: pen)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CanvasPainter old) => true;
}
