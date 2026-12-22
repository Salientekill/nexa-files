import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/insights.dart';
import '../../core/platform_bridge.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import 'index_status.dart';
import '../widgets/line_icon.dart';

/// Primeira tela da Análise: uso real do volume e quanto dá para liberar. Tocar no uso abre o gasto por categoria.
class StorageHero extends StatefulWidget {
  const StorageHero({
    super.key,
    required this.root,
    required this.volume,
    required this.index,
    required this.summary,
    required this.freeable,
    required this.ready,
    required this.onReview,
    required this.onOpenKind,
  });

  final String root;
  final StorageVolume? volume;
  final IndexInfo? index;
  final NodeSummary? summary; // totais de [root] (null até chegarem do índice)
  final int freeable;
  final bool ready; // recomendações calculadas
  final VoidCallback onReview;
  final void Function(FileKind) onOpenKind;

  @override
  State<StorageHero> createState() => _StorageHeroState();
}

class _StorageHeroState extends State<StorageHero> {
  bool _kinds = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final service = StorageIndexService.instance;
    final v = widget.volume != null && widget.volume!.total > 0 ? widget.volume : null;
    final idx = widget.index, summary = widget.summary;
    final busy = service.isBusy(widget.root);
    final muted = TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant);
    final name = v?.label ?? AppState.instance.friendlyPath(widget.root);
    final used = v?.usedFraction ?? 0;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: idx == null ? null : _kinds,
            child: InkWell(
              onTap: idx == null ? null : () => setState(() => _kinds = !_kinds),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    if (v != null) ...[
                      UsageRing(used, size: 64, stroke: 6.7, color: used >= .9 ? null : scheme.primary),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v != null
                                ? l.analysisUsedOfTotal(formatBytes(v.used), formatBytes(v.total))
                                : summary != null
                                ? formatBytes(summary.size)
                                : name,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text([name, if (idx != null) analyzedAgo(idx.scannedAt)].join(' · '), style: muted),
                        ],
                      ),
                    ),
                    if (idx != null)
                      LineIcon(
                        _kinds ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (_kinds && idx != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: _UsageDonut(kinds: summary?.kinds ?? const {}, volume: v, onOpenKind: widget.onOpenKind),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Divider(height: 1, color: scheme.outlineVariant),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (idx != null)
                  _headline(context, muted)
                else
                  Text(
                    busy ? l.analysisAnalyzingStorage : l.analysisNotAnalyzedYet,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                if (busy) ...[
                  const SizedBox(height: 10),
                  const LinearProgressIndicator(minHeight: 2),
                  const SizedBox(height: 6),
                  Text(
                    idx == null
                        ? l.analysisFirstScanProgress(service.scanned)
                        : l.analysisUpdatingProgress(service.scanned),
                    style: muted,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _headline(BuildContext context, TextStyle muted) {
    final l = context.l10n;
    if (!widget.ready) return Text(l.analysisCalculatingFreeable, style: muted);
    if (widget.freeable == 0) return Text(l.analysisNothingToFree, style: muted);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.analysisYouCanFree, style: muted),
              Text(
                formatBytes(widget.freeable),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700),
          ),
          onPressed: widget.onReview,
          child: Text(l.analysisReview),
        ),
      ],
    );
  }
}

/// Rosca fina por categoria sobre a capacidade do volume (o trilho é o espaço livre), com o % usado no
/// centro e a legenda em duas colunas ao lado. Tocar numa categoria abre a lista dela.
class _UsageDonut extends StatelessWidget {
  const _UsageDonut({required this.kinds, required this.volume, required this.onOpenKind});
  final Map<FileKind, int> kinds;
  final StorageVolume? volume;
  final void Function(FileKind) onOpenKind;

  static const _size = 124.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final b = Theme.of(context).brightness;
    final v = volume;
    final slices = usageBreakdown(kinds, used: v?.used);
    final used = slices.fold<int>(0, (s, x) => s + x.$2);
    final whole = v?.total ?? used;
    final systemColor = scheme.onSurfaceVariant; // neutro: não é uma categoria de arquivo
    final rows = [
      for (final (k, bytes) in slices) (k, k?.color(b) ?? systemColor, _shortLabel(context.l10n, k), bytes),
      if (v != null && v.free > 0) (null, scheme.surfaceContainerHighest, context.l10n.analysisFree, v.free),
    ];
    final fraction = whole > 0 ? (v?.used ?? used) / whole : 0.0;
    return Row(
      children: [
        Semantics(
          label: context.l10n.analysisDonutLabel(
            formatPercent(fraction),
            rows.map((r) => '${r.$3}: ${formatBytes(r.$4)}').join(', '),
          ),
          child: SizedBox.square(
            dimension: _size,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, t, child) => CustomPaint(
                painter: _RingPainter(
                  [for (final (k, bytes) in slices) (k?.color(b) ?? systemColor, whole > 0 ? bytes / whole : 0.0)],
                  scheme.surfaceContainerHighest,
                  t,
                ),
                child: child,
              ),
              child: ExcludeSemantics(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${(fraction * 100).round()}%',
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.1),
                      ),
                      Text(
                        context.l10n.analysisUsedLower,
                        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth / (c.maxWidth / 150).floor().clamp(2, 5);
                return Wrap(
                  children: [
                    for (final (k, color, label, bytes) in rows)
                      SizedBox(
                        width: w,
                        child: _LegendItem(color, label, bytes, k == null ? null : () => onOpenKind(k)),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem(this.color, this.label, this.bytes, this.onTap);
  final Color color;
  final String label;
  final int bytes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8), // 48 dp de alvo de toque
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
                  Text(formatBytes(bytes), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Anel fino: fatias na ordem da legenda a partir do topo, 2 px de folga entre elas, trilho = livre.
/// [t] (0..1) revela as fatias no sentido horário.
class _RingPainter extends CustomPainter {
  _RingPainter(this.segments, this.track, this.t);
  final List<(Color, double)> segments; // cor e fração do total
  final Color track;
  final double t;

  static const _stroke = 11.0, _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (size.shortestSide - _stroke) / 2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    canvas.drawArc(rect, 0, 2 * pi, false, paint..color = track);
    final gap = _gap / radius; // folga em radianos
    final end = -pi / 2 + 2 * pi * t;
    var start = -pi / 2;
    for (final (color, f) in segments) {
      final sweep = 2 * pi * f;
      final visible = min(start + sweep, end) - start - gap;
      if (visible > 0.01) canvas.drawArc(rect, start + gap / 2, visible, false, paint..color = color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.track != track || !_same(old.segments, segments);

  static bool _same(List<(Color, double)> a, List<(Color, double)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Nomes curtos para caber na legenda de duas colunas ao lado do anel.
String _shortLabel(AppLocalizations l, FileKind? k) => switch (k) {
  null => l.analysisSystem,
  FileKind.archive => 'ZIP/RAR',
  FileKind.apk => 'APKs',
  FileKind.document => 'Docs',
  _ => k.label,
};
