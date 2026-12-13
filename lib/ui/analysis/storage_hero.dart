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

/// Primeira tela da Análise: uso real do volume, rosca por categoria, quanto dá para liberar e a
/// troca de volume / "Pasta atual".
class StorageHero extends StatelessWidget {
  const StorageHero({
    super.key,
    required this.volumes,
    required this.root,
    required this.volume,
    required this.index,
    required this.summary,
    required this.freeable,
    required this.ready,
    required this.onSelect,
    required this.onPickFolder,
    required this.onReview,
    required this.onOpenKind,
  });

  final List<StorageVolume> volumes;
  final String root;
  final StorageVolume? volume;
  final IndexInfo? index;
  final NodeSummary? summary; // totais de [root] (null até chegarem do índice)
  final int freeable;
  final bool ready; // recomendações calculadas
  final void Function(String) onSelect;
  final VoidCallback onPickFolder;
  final VoidCallback onReview;
  final void Function(FileKind) onOpenKind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final service = StorageIndexService.instance;
    final v = volume != null && volume!.total > 0 ? volume : null;
    final idx = index;
    final busy = service.isBusy(root);
    final muted = TextStyle(fontSize: 13, color: scheme.onSurfaceVariant);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        v?.label ?? AppState.instance.friendlyPath(root),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        [
                          if (v != null) context.l10n.analysisUsedOfTotal(formatBytes(v.used), formatBytes(v.total)),
                          if (v == null && summary != null) formatBytes(summary!.size),
                          if (idx != null) analyzedAgo(idx.scannedAt),
                        ].join(' • '),
                        style: muted,
                      ),
                    ],
                  ),
                ),
                IndexRefreshButton(path: root),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 14),
                  if (idx != null) ...[
                    _UsageDonut(kinds: summary?.kinds ?? const {}, volume: v, onOpenKind: onOpenKind),
                  ] else
                    Text(
                      busy ? context.l10n.analysisAnalyzingStorage : context.l10n.analysisNotAnalyzedYet,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  if (busy) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(minHeight: 2),
                    const SizedBox(height: 6),
                    Text(
                      idx == null
                          ? context.l10n.analysisFirstScanProgress(service.scanned)
                          : context.l10n.analysisUpdatingProgress(service.scanned),
                      style: muted,
                    ),
                  ],
                  if (idx != null) ...[const SizedBox(height: 18), _headline(context)],
                  const SizedBox(height: 14),
                  _chips(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headline(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (!ready) {
      return Text(context.l10n.analysisCalculatingFreeable, style: TextStyle(color: scheme.onSurfaceVariant));
    }
    if (freeable == 0) {
      return Text(context.l10n.analysisNothingToFree, style: TextStyle(color: scheme.onSurfaceVariant));
    }
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.analysisYouCanFree, style: TextStyle(color: scheme.onSurfaceVariant)),
              Text(formatBytes(freeable), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        FilledButton(onPressed: onReview, child: Text(context.l10n.analysisReview)),
      ],
    );
  }

  Widget _chips(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final vol in volumes) ...[
          ChoiceChip(
            avatar: Icon(volumeIcon(vol), size: 18),
            label: Text(vol.label),
            selected: vol.path == root,
            showCheckmark: false,
            onSelected: (_) => onSelect(vol.path),
          ),
          const SizedBox(width: 8),
        ],
        ChoiceChip(
          avatar: const Icon(Icons.folder_open_rounded, size: 18),
          label: Text(context.l10n.analysisCurrentFolder),
          tooltip: context.l10n.analysisCurrentFolderHint,
          selected: volume == null,
          showCheckmark: false,
          onSelected: (_) => onPickFolder(),
        ),
      ],
    ),
  );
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
