import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../l10n/l10n.dart';
import '../../core/storage_history.dart';
import '../home/hub_tools.dart';

/// Espaço usado ao longo do tempo (uma foto por dia), com o resumo de quanto cresceu.
class HistoryCard extends StatefulWidget {
  const HistoryCard({super.key, required this.root});
  final String root;

  @override
  State<HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<HistoryCard> {
  int _days = 30;
  int? _sel; // ponto destacado (toque longo / mouse)

  @override
  void initState() {
    super.initState();
    StorageHistory.instance.load();
  }

  String _day(DateTime d) {
    final (dd, mm) = (d.day.toString().padLeft(2, '0'), d.month.toString().padLeft(2, '0'));
    return isPortuguese ? '$dd/$mm' : '$mm/$dd';
  }

  String _signed(int bytes) => '${bytes < 0 ? '−' : '+'}${formatBytes(bytes.abs())}';

  String _summary(List<StorageSnapshot> all) {
    final g = growthOver(all, days: 30, now: DateTime.now());
    final l = context.l10n;
    if (g == null) return l.analysisHistoryStartsToday;
    final head = g.delta >= 0
        ? l.analysisGrewLast30(formatBytes(g.delta))
        : l.analysisShrankLast30(formatBytes(-g.delta));
    if (g.folder == null) return '$head.';
    return l.analysisGrowthTopFolder(head, g.folder!, _signed(g.folderDelta));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: StorageHistory.instance,
    builder: (context, _) {
      final scheme = Theme.of(context).colorScheme;
      final all = StorageHistory.instance.of(widget.root);
      final from = DateTime.now().subtract(Duration(days: _days));
      final points = all.where((s) => s.date.isAfter(from)).toList();
      final sel = _sel != null && _sel! < points.length ? points[_sel!] : null;
      final muted = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_summary(all), style: const TextStyle(fontWeight: FontWeight.w600)),
              // Com menos de dois registros não há curva para mostrar: só o aviso acima.
              if (all.length >= 2) ...[
                const SizedBox(height: 12),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: 30, label: Text(context.l10n.nDays(30))),
                    ButtonSegment(value: 90, label: Text(context.l10n.nDays(90))),
                    ButtonSegment(value: 365, label: Text(context.l10n.analysisOneYear)),
                  ],
                  selected: {_days},
                  onSelectionChanged: (s) => setState(() {
                    _days = s.first;
                    _sel = null;
                  }),
                ),
                const SizedBox(height: 12),
                Text(
                  sel != null
                      ? context.l10n.analysisDayUsed(_day(sel.date), formatBytes(sel.used))
                      : points.isEmpty
                      ? context.l10n.analysisNoRecordsPeriod
                      : context.l10n.analysisUsedSpaceHint,
                  style: muted,
                ),
                const SizedBox(height: 8),
                if (points.length >= 2)
                  Semantics(
                    label: context.l10n.analysisHistoryChartLabel(
                      formatBytes(points.first.used),
                      _day(points.first.date),
                      formatBytes(points.last.used),
                      _day(points.last.date),
                    ),
                    child: ExcludeSemantics(child: _chart(context, points)),
                  ),
              ],
            ],
          ),
        ),
      );
    },
  );

  Widget _chart(BuildContext context, List<StorageSnapshot> points) {
    final scheme = Theme.of(context).colorScheme;
    void pick(Offset at, double width) {
      final i = ((at.dx / width) * (points.length - 1)).round().clamp(0, points.length - 1);
      if (i != _sel) setState(() => _sel = i);
    }

    void clear() => setState(() => _sel = null);
    return LayoutBuilder(
      builder: (context, c) => MouseRegion(
        onHover: (e) => pick(e.localPosition, c.maxWidth),
        onExit: (_) => clear(),
        child: GestureDetector(
          onLongPressStart: (d) => pick(d.localPosition, c.maxWidth),
          onLongPressMoveUpdate: (d) => pick(d.localPosition, c.maxWidth),
          onLongPressEnd: (_) => clear(),
          child: SizedBox(
            height: 140,
            width: c.maxWidth,
            child: CustomPaint(
              painter: _LinePainter(
                [for (final p in points) p.used.toDouble()],
                line: toolColor('report'),
                grid: scheme.outlineVariant,
                surface: scheme.surfaceContainerHigh,
                label: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                first: _day(points.first.date),
                last: _day(points.last.date),
                selected: _sel,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha de 2px com um único eixo (rótulos de mínimo e máximo à esquerda, datas embaixo) e o
/// ponto destacado com anel na cor da superfície.
class _LinePainter extends CustomPainter {
  _LinePainter(
    this.values, {
    required this.line,
    required this.grid,
    required this.surface,
    required this.label,
    required this.first,
    required this.last,
    this.selected,
  });

  final List<double> values;
  final Color line, grid, surface;
  final TextStyle label;
  final String first, last;
  final int? selected;

  TextPainter _text(String s) => TextPainter(
    text: TextSpan(text: s, style: label),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    var lo = values.reduce((a, b) => a < b ? a : b), hi = values.reduce((a, b) => a > b ? a : b);
    if (hi - lo < 1) {
      hi += 1;
      lo -= 1;
    }
    final top = _text(formatBytes(hi.round())), bottom = _text(formatBytes(lo.round()));
    final left = (top.width > bottom.width ? top.width : bottom.width) + 8;
    const dateH = 18.0, pad = 6.0;
    final plot = Rect.fromLTRB(left, pad, size.width - pad, size.height - dateH);
    final hair = Paint()
      ..color = grid
      ..strokeWidth = 1;
    canvas
      ..drawLine(plot.topLeft, plot.topRight, hair)
      ..drawLine(plot.bottomLeft, plot.bottomRight, hair);
    top.paint(canvas, Offset(0, plot.top - top.height / 2));
    bottom.paint(canvas, Offset(0, plot.bottom - bottom.height / 2));
    final a = _text(first), z = _text(last);
    a.paint(canvas, Offset(plot.left, plot.bottom + 4));
    z.paint(canvas, Offset(plot.right - z.width, plot.bottom + 4));

    Offset at(int i) => Offset(
      plot.left + plot.width * i / (values.length - 1),
      plot.bottom - plot.height * (values[i] - lo) / (hi - lo),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final dot = selected ?? values.length - 1;
    if (selected != null) canvas.drawLine(Offset(at(dot).dx, plot.top), Offset(at(dot).dx, plot.bottom), hair);
    canvas
      ..drawCircle(at(dot), 6, Paint()..color = surface)
      ..drawCircle(at(dot), 4, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.selected != selected || old.values != values || old.line != line || old.label != label;
}
