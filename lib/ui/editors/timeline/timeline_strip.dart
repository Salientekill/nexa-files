import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/fs.dart';
import '../../../core/timeline.dart';
import '../../../l10n/l10n.dart';
import '../../widgets/line_icon.dart';

const _clipHeight = 60.0, _spanHeight = 34.0, _handle = 18.0, _square = 64.0;

/// Faixas do projeto: os trechos em cima e, embaixo, textos e músicas. O ponto atual fica parado no meio da tela e
/// as faixas correm por baixo dele.
class TimelineStrip extends StatefulWidget {
  const TimelineStrip({
    super.key,
    required this.timeline,
    required this.position,
    required this.scale,
    required this.thumbs,
    required this.selected,
    required this.onSeek,
    required this.onSelect,
    required this.onMove,
    required this.onPassage,
    required this.onChange,
    required this.onChangeEnd,
  });

  final Timeline timeline;
  final ValueNotifier<Duration> position;
  final double scale; // dp por segundo
  final Map<String, List<ImageProvider>> thumbs;
  final int? selected; // id do trecho ou da faixa
  final ValueChanged<Duration> onSeek;
  final ValueChanged<int?> onSelect;
  final void Function(int from, int to) onMove;
  final ValueChanged<int> onPassage;
  final ValueChanged<Timeline> onChange; // durante o arraste
  final VoidCallback onChangeEnd;

  @override
  State<TimelineStrip> createState() => _TimelineStripState();
}

class _TimelineStripState extends State<TimelineStrip> {
  late final _scroll = ScrollController(initialScrollOffset: _x(widget.position.value));
  bool _following = false; // a rolagem em curso é nossa, não do dedo
  int? _moving; // índice do trecho sendo arrastado para outro lugar
  Timeline? _before; // projeto no início do arraste de uma ponta
  double _dx = 0;

  double _x(Duration d) => d.inMicroseconds / 1e6 * widget.scale;
  Duration _time(double x) => Duration(microseconds: (x / widget.scale * 1e6).round());

  @override
  void initState() {
    super.initState();
    widget.position.addListener(_follow);
  }

  @override
  void didUpdateWidget(TimelineStrip old) {
    super.didUpdateWidget(old);
    if (old.scale != widget.scale || old.timeline != widget.timeline) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
    }
  }

  @override
  void dispose() {
    widget.position.removeListener(_follow);
    _scroll.dispose();
    super.dispose();
  }

  void _follow() {
    if (!mounted || !_scroll.hasClients) return;
    final x = min(_x(widget.position.value), _scroll.position.maxScrollExtent);
    if ((x - _scroll.offset).abs() < .5) return;
    _following = true;
    _scroll.jumpTo(x);
    _following = false;
  }

  /// Arraste de uma ponta ou de uma faixa: [change] recebe o total andado desde o começo.
  Widget _drag({required Widget child, required Timeline Function(Timeline before, Duration by) change}) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) {
          _before = widget.timeline;
          _dx = 0;
        },
        onHorizontalDragUpdate: (d) {
          _dx += d.delta.dx;
          widget.onChange(change(_before!, _time(_dx)));
        },
        onHorizontalDragEnd: (_) => widget.onChangeEnd(),
        onHorizontalDragCancel: () {
          if (_before != null && _dx != 0) widget.onChangeEnd();
        },
        child: child,
      );

  Widget _grip(Color color, {required bool left}) => Container(
    width: _handle,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.horizontal(
        left: left ? const Radius.circular(8) : Radius.zero,
        right: left ? Radius.zero : const Radius.circular(8),
      ),
    ),
    child: LineIcon(
      left ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
      size: 18,
      color: ThemeData.estimateBrightnessForColor(color) == Brightness.dark ? Colors.white : Colors.black,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = widget.timeline;
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final half = box.maxWidth / 2;
        return Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.axis == Axis.horizontal && n is ScrollUpdateNotification && !_following) {
                  widget.onSeek(_time(n.metrics.pixels.clamp(0, _x(t.total))));
                }
                return false;
              },
              child: SingleChildScrollView(
                child: SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: half),
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => widget.onSelect(null),
                    child: Container(
                      width: max(1, _x(t.total)),
                      constraints: BoxConstraints(minHeight: box.maxHeight), // tocar no vazio tira a seleção
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: _clipHeight,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                for (final (i, c) in t.clips.indexed) _clip(i, c, scheme),
                                for (var i = 0; i < t.clips.length - 1; i++)
                                  // Some ao lado do selecionado, para não cobrir as alças.
                                  if (t.clips[i].id != widget.selected && t.clips[i + 1].id != widget.selected)
                                    _joint(i, scheme),
                              ],
                            ),
                          ),
                          for (final s in t.spans) _span(s, scheme),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: half - 1,
              top: 0,
              bottom: 0,
              child: IgnorePointer(child: Container(width: 2, color: scheme.onSurface)),
            ),
            if (_moving != null) Positioned.fill(child: _reorder(t, scheme)),
          ],
        );
      },
    );
  }

  Widget _clip(int i, TimelineClip c, ColorScheme scheme) {
    final selected = widget.selected == c.id;
    final body = _ClipFrames(clip: c, thumbs: widget.thumbs[c.path] ?? const [], width: _x(c.length));
    return Positioned(
      key: ValueKey(c.id),
      left: _x(widget.timeline.startOf(i)),
      width: _x(c.length),
      top: 0,
      bottom: 0,
      child: Semantics(
        label: baseName(c.path),
        selected: selected,
        button: true,
        child: LongPressDraggable<int>(
          data: i,
          maxSimultaneousDrags: widget.timeline.clips.length > 1 ? 1 : 0,
          onDragStarted: () => setState(() => _moving = i),
          onDragEnd: (_) => setState(() => _moving = null),
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: Transform.translate(
            offset: const Offset(-_square / 2, -_square / 2),
            child: Opacity(opacity: .85, child: _thumb(c)),
          ),
          child: GestureDetector(
            onTap: () => widget.onSelect(selected ? null : c.id),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 1),
              foregroundDecoration: selected
                  ? BoxDecoration(
                      border: Border.all(color: scheme.primary, width: 2.5),
                      borderRadius: BorderRadius.circular(8),
                    )
                  : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    body,
                    if (selected && _x(c.length) > _handle * 2) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _drag(
                          change: (before, by) => before.trim(i, left: true, by: by),
                          child: _grip(scheme.primary, left: true),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _drag(
                          change: (before, by) => before.trim(i, left: false, by: by),
                          child: _grip(scheme.primary, left: false),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Botão da passagem, na emenda entre dois trechos.
  Widget _joint(int i, ColorScheme scheme) {
    final set = widget.timeline.clips[i].passage != null;
    return Positioned(
      left: _x(widget.timeline.startOf(i + 1)) - 20,
      top: (_clipHeight - 40) / 2,
      width: 40,
      height: 40,
      child: Semantics(
        label: context.l10n.timelineTransition,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onPassage(i),
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: set ? scheme.primary : Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.black54),
              ),
              child: LineIcon(
                set ? Icons.compare_rounded : Icons.add_rounded,
                size: 16,
                color: set ? scheme.onPrimary : Colors.black,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _span(TimelineSpan s, ColorScheme scheme) {
    final selected = widget.selected == s.id;
    final color = s is MusicSpan ? const Color(0xFF1B9E77) : const Color(0xFF8E5BD9);
    final total = widget.timeline.total;
    Duration clamp(Duration v, Duration lo, Duration hi) => v < lo ? lo : (v > hi ? hi : v);
    final row = Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: selected ? Border.all(color: Colors.white, width: 2) : null,
      ),
      child: Row(
        children: [
          if (selected)
            _drag(
              change: (b, by) =>
                  b.putSpan(s.at(clamp(_spanIn(b, s.id).start + by, Duration.zero, s.end - minClip), s.end)),
              child: _grip(color, left: true),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: switch (s) {
                MusicSpan() => Text(
                  baseName(s.path),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                OverlaySpan() => Align(
                  alignment: Alignment.centerLeft,
                  child: Image.memory(s.image, fit: BoxFit.contain, gaplessPlayback: true),
                ),
              },
            ),
          ),
          if (selected)
            _drag(
              change: (b, by) => b.putSpan(s.at(s.start, clamp(_spanIn(b, s.id).end + by, s.start + minClip, total))),
              child: _grip(color, left: false),
            ),
        ],
      ),
    );
    return Padding(
      key: ValueKey(s.id),
      padding: EdgeInsets.only(left: _x(s.start)),
      child: SizedBox(
        width: max(_handle * 2 + 4, _x(s.end - s.start)),
        height: _spanHeight,
        child: Semantics(
          selected: selected,
          button: true,
          child: GestureDetector(
            onTap: () => widget.onSelect(selected ? null : s.id),
            child: selected
                ? _drag(
                    change: (b, by) {
                      final from = _spanIn(b, s.id), length = from.end - from.start;
                      final start = clamp(
                        from.start + by,
                        Duration.zero,
                        total > length ? total - length : Duration.zero,
                      );
                      return b.putSpan(from.at(start, start + length));
                    },
                    child: row,
                  )
                : row,
          ),
        ),
      ),
    );
  }

  static TimelineSpan _spanIn(Timeline t, int id) => t.spans.firstWhere((s) => s.id == id);

  Widget _thumb(TimelineClip c) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: SizedBox.square(
      dimension: _square - 6,
      child: _ClipFrames(clip: c, thumbs: widget.thumbs[c.path] ?? const [], width: _square - 6),
    ),
  );

  /// Durante a mudança de ordem, todos os trechos viram quadrados iguais: cabe ver e soltar em qualquer lugar.
  Widget _reorder(Timeline t, ColorScheme scheme) => ColoredBox(
    color: scheme.surface,
    child: Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            for (final (i, c) in t.clips.indexed)
              DragTarget<int>(
                onAcceptWithDetails: (d) {
                  if (d.data != i) widget.onMove(d.data, i);
                },
                builder: (_, over, _) => AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: over.isEmpty ? _square : _square + 14,
                  height: _square,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: over.isEmpty ? Colors.transparent : scheme.primary, width: 2.5),
                  ),
                  child: Opacity(opacity: i == _moving ? .35 : 1, child: _thumb(c)),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Miniaturas do trecho, cada uma do momento do arquivo em que está.
class _ClipFrames extends StatelessWidget {
  const _ClipFrames({required this.clip, required this.thumbs, required this.width});
  final TimelineClip clip;
  final List<ImageProvider> thumbs;
  final double width;

  @override
  Widget build(BuildContext context) {
    final count = (width / 56).ceil().clamp(1, 80);
    ImageProvider pick(int i) {
      if (clip.isPhoto) return thumbs.first;
      final at = clip.start + (clip.end - clip.start) * ((i + .5) / count);
      return thumbs[(at.inMicroseconds / max(1, clip.source.inMicroseconds) * thumbs.length).floor().clamp(
        0,
        thumbs.length - 1,
      )];
    }

    return ColoredBox(
      color: const Color(0xFF2B2F36),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (thumbs.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < count; i++)
                  Expanded(
                    child: Image(image: pick(i), fit: BoxFit.cover, gaplessPlayback: true),
                  ),
              ],
            ),
          if (width > 70)
            Positioned(
              left: 22,
              bottom: 3,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    '${(clip.length.inMilliseconds / 1000).toStringAsFixed(1)}s'
                    '${clip.speed == 1 ? '' : ' · ${clip.speed}×'}',
                    style: const TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
