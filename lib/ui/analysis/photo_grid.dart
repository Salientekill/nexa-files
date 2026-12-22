import 'dart:async';
import 'dart:math';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../l10n/l10n.dart';

const _minCols = 2, _maxCols = 7;

/// Trecho da lista que cai num mesmo mês: [month] é null para itens sem data.
typedef MonthSection = ({DateTime? month, int start, int count});

/// Divide [dates] (já em ordem) em trechos seguidos do mesmo mês.
List<MonthSection> monthSections(List<DateTime?> dates) {
  final out = <MonthSection>[];
  for (var i = 0; i < dates.length; i++) {
    final d = dates[i];
    final m = d == null ? null : DateTime(d.year, d.month);
    if (out.isNotEmpty && out.last.month == m) {
      out.last = (month: m, start: out.last.start, count: out.last.count + 1);
    } else {
      out.add((month: m, start: i, count: 1));
    }
  }
  return out;
}

/// Grade de fotos: títulos por mês (quando ordenada por data), pinça muda o número de colunas
/// e, ao rolar, um balão mostra o mês do ponto em que se está.
class PhotoGrid extends StatefulWidget {
  const PhotoGrid({
    super.key,
    required this.items,
    required this.controller,
    required this.header,
    required this.tile,
    required this.onNearEnd,
    required this.byDate,
    required this.total,
    required this.onNeed,
  });

  final List<AnalysisItem> items;
  final ScrollController controller;
  final Widget header;
  final Widget Function(AnalysisItem item, int index) tile;
  final VoidCallback onNearEnd;
  final bool byDate;

  /// Tamanho da lista inteira: a grade já tem esse tamanho (o que falta aparece vazio), então a
  /// barra de rolagem cobre a galeria toda.
  final int total;

  /// Pede que a lista seja carregada até [index] (chamado quando a rolagem para num trecho vazio).
  final ValueChanged<int> onNeed;

  @override
  State<PhotoGrid> createState() => _PhotoGridState();
}

class _PhotoGridState extends State<PhotoGrid> {
  final _pointers = <int, Offset>{};
  double? _pinchStart; // distância entre os dedos quando o segundo encostou
  double _pinch = 1;
  String? _bubble;
  double _bubbleAt = 0;
  Timer? _hideBubble, _needTimer;
  int _wanted = -1;

  @override
  void dispose() {
    _hideBubble?.cancel();
    _needTimer?.cancel();
    super.dispose();
  }

  int _columns(double width) {
    final saved = AppState.instance.settings.galleryColumns;
    return saved > 0 ? saved : max(3, (width / 120).ceil());
  }

  double get _spread {
    final p = _pointers.values.toList();
    return (p[0] - p[1]).distance;
  }

  // Listener (fora da disputa de gestos): a rolagem com um dedo continua funcionando normal.
  void _down(PointerDownEvent e) {
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2) _pinchStart = _spread;
  }

  void _move(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
    final start = _pinchStart;
    if (start != null && start > 0 && _pointers.length == 2) _pinch = _spread / start;
  }

  void _up(PointerEvent e, double width) {
    _pointers.remove(e.pointer);
    if (_pinchStart == null) return;
    final cols = _columns(width);
    final next = _pinch > 1.25 ? cols - 1 : (_pinch < .8 ? cols + 1 : cols);
    _pinchStart = null;
    _pinch = 1;
    if (next == cols || next < _minCols || next > _maxCols) return;
    final app = AppState.instance;
    setState(() => app.updateSettings(app.settings.copyWith(galleryColumns: next)));
  }

  // Só pede depois que a rolagem assenta: arrastar a barra passa por milhares de quadros vazios.
  Widget _placeholder(int index, Color color) {
    if (index > _wanted) _wanted = index;
    _needTimer?.cancel();
    _needTimer = Timer(const Duration(milliseconds: 300), () => widget.onNeed(_wanted));
    return ColoredBox(color: color);
  }

  bool _onScroll(ScrollNotification n, String Function(DateTime?) label) {
    if (!widget.byDate || widget.total < 60 || n.depth != 0) return false;
    final m = n.metrics;
    if (m.maxScrollExtent <= 0) return false;
    final f = (m.pixels / m.maxScrollExtent).clamp(0.0, 1.0);
    final at = (f * (widget.total - 1)).round();
    if (at >= widget.items.length) return false; // trecho ainda vazio: fica o último mês mostrado
    final item = widget.items[at];
    _hideBubble?.cancel();
    _hideBubble = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _bubble = null);
    });
    setState(() {
      _bubble = label(item.modified);
      _bubbleAt = f;
    });
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final fmt = DateFormat.yMMMM(Localizations.localeOf(context).toString());
    String label(DateTime? d) => d == null ? l.galleryNoDate : toBeginningOfSentenceCase(fmt.format(d));
    final items = widget.items;
    final sections = widget.byDate
        ? monthSections([for (final i in items) i.modified])
        : [(month: null, start: 0, count: items.length)];
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - 16, cols = _columns(width);
        final delegate = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
        );
        return Listener(
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: (e) => _up(e, width),
          onPointerCancel: (e) => _up(e, width),
          child: Stack(
            children: [
              NotificationListener<ScrollNotification>(
                onNotification: (n) => _onScroll(n, label),
                child: CustomScrollView(
                  controller: widget.controller,
                  slivers: [
                    SliverToBoxAdapter(child: widget.header),
                    for (final s in sections) ...[
                      if (widget.byDate)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                            child: Text(label(s.month), style: Theme.of(context).textTheme.titleSmall),
                          ),
                        ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        sliver: SliverGrid.builder(
                          gridDelegate: delegate,
                          itemCount: s.count,
                          itemBuilder: (_, i) {
                            final at = s.start + i;
                            if (at >= items.length - 60) widget.onNearEnd();
                            return widget.tile(items[at], at);
                          },
                        ),
                      ),
                    ],
                    if (widget.total > items.length)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                        sliver: SliverGrid.builder(
                          gridDelegate: delegate,
                          itemCount: widget.total - items.length,
                          itemBuilder: (_, i) => _placeholder(items.length + i, scheme.surfaceContainerHighest),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 96)),
                  ],
                ),
              ),
              if (_bubble case final text?)
                Positioned(
                  right: 28,
                  top: 8 + _bubbleAt * max(0, box.maxHeight - 64),
                  child: IgnorePointer(
                    child: Material(
                      color: scheme.secondaryContainer,
                      elevation: 2,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Text(text, style: TextStyle(color: scheme.onSecondaryContainer)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
