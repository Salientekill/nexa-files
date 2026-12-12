import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/insights.dart';
import '../../core/platform_bridge.dart';
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../widgets/common.dart';
import 'index_status.dart';

/// Primeira tela da Análise: uso real do volume, barra por categoria, quanto dá para liberar e a
/// troca de volume / "Pasta atual".
class StorageHero extends StatelessWidget {
  const StorageHero({
    super.key,
    required this.volumes,
    required this.root,
    required this.volume,
    required this.index,
    required this.freeable,
    required this.ready,
    required this.onSelect,
    required this.onPickFolder,
    required this.onReview,
  });

  final List<StorageVolume> volumes;
  final String root;
  final StorageVolume? volume;
  final StorageIndex? index;
  final int freeable;
  final bool ready; // recomendações calculadas
  final void Function(String) onSelect;
  final VoidCallback onPickFolder;
  final VoidCallback onReview;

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
                          if (v != null) '${formatBytes(v.used)} de ${formatBytes(v.total)} usados',
                          if (v == null && idx?.nodeAt(root) != null) formatBytes(idx!.nodeAt(root)!.size),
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
                    _UsageBar(kinds: idx.sizeByKind(root), volume: v),
                  ] else
                    Text(
                      busy ? 'Analisando o armazenamento…' : 'Ainda não analisado. Toque em atualizar para começar.',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  if (busy) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(minHeight: 2),
                    const SizedBox(height: 6),
                    Text(
                      '${idx == null ? 'Primeira análise' : 'Atualizando'}: '
                      '${plural(service.scanned, 'arquivo', 'arquivos')}',
                      style: muted,
                    ),
                  ],
                  if (idx != null) ...[const SizedBox(height: 18), _headline(context)],
                  const SizedBox(height: 14),
                  _chips(),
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
      return Text('Calculando o que dá para liberar…', style: TextStyle(color: scheme.onSurfaceVariant));
    }
    if (freeable == 0) {
      return Text('Nada para liberar agora. Tudo em ordem!', style: TextStyle(color: scheme.onSurfaceVariant));
    }
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Você pode liberar', style: TextStyle(color: scheme.onSurfaceVariant)),
              Text(formatBytes(freeable), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        FilledButton(onPressed: onReview, child: const Text('Revisar')),
      ],
    );
  }

  Widget _chips() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final vol in volumes) ...[
          ChoiceChip(
            avatar: Icon(vol.removable ? Icons.sd_card_rounded : Icons.smartphone_rounded, size: 18),
            label: Text(vol.label),
            selected: vol.path == root,
            showCheckmark: false,
            onSelected: (_) => onSelect(vol.path),
          ),
          const SizedBox(width: 8),
        ],
        ChoiceChip(
          avatar: const Icon(Icons.folder_open_rounded, size: 18),
          label: const Text('Pasta atual'),
          tooltip: 'Analisar a pasta aberta na aba Arquivos',
          selected: volume == null,
          showCheckmark: false,
          onSelected: (_) => onPickFolder(),
        ),
      ],
    ),
  );
}

/// Barra empilhada por categoria (sobre a capacidade do volume, o resto é o espaço livre) com legenda.
class _UsageBar extends StatelessWidget {
  const _UsageBar({required this.kinds, required this.volume});
  final Map<FileKind, int> kinds;
  final StorageVolume? volume;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final b = Theme.of(context).brightness;
    final v = volume;
    final slices = usageBreakdown(kinds, used: v?.used);
    final whole = v?.total ?? slices.fold<int>(0, (s, x) => s + x.$2);
    final systemColor = scheme.onSurfaceVariant; // neutro: não é uma categoria de arquivo
    final rows = [
      for (final (k, bytes) in slices) (k?.color(b) ?? systemColor, k?.label ?? 'Sistema e apps', bytes),
      if (v != null && v.free > 0) (scheme.surfaceContainerHighest, 'Livre', v.free),
    ];
    final text = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: rows.map((r) => '${r.$2}: ${formatBytes(r.$3)}').join(', '),
          child: SizedBox(
            height: 14,
            width: double.infinity,
            child: CustomPaint(
              painter: _StackPainter([
                for (final (k, bytes) in slices) (k?.color(b) ?? systemColor, whole > 0 ? bytes / whole : 0.0),
              ], scheme.surfaceContainerHighest),
            ),
          ),
        ),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final (color, label, bytes) in rows)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                    ),
                    const SizedBox(width: 6),
                    Text('$label ${formatBytes(bytes)}', style: text),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StackPainter extends CustomPainter {
  _StackPainter(this.segments, this.track);
  final List<(Color, double)> segments; // cor e fração do total
  final Color track;

  static const _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)));
    var x = 0.0;
    for (final (color, f) in segments) {
      final w = f * size.width;
      if (w < 1) continue; // fatia invisível: a legenda ainda a mostra
      canvas.drawRect(Rect.fromLTWH(x, 0, (w - _gap).clamp(1, w), size.height), Paint()..color = color);
      x += w;
    }
    if (x < size.width) canvas.drawRect(Rect.fromLTWH(x, 0, size.width - x, size.height), Paint()..color = track);
  }

  @override
  bool shouldRepaint(_StackPainter old) => old.track != track || !_same(old.segments, segments);

  static bool _same(List<(Color, double)> a, List<(Color, double)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
