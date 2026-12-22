import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/overview.dart';
import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';

const _maxBlocks = 60;
const _minBlock = Size(64, 46); // menor que isto não cabe o nome: vai para "menores"

/// Itens de uma pasta em blocos proporcionais ao tamanho. Os pequenos demais para ler viram um bloco só.
class Treemap extends StatelessWidget {
  const Treemap({
    super.key,
    required this.entries,
    required this.total,
    required this.bytes,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.onRest,
  });
  final List<SizedEntry> entries; // maiores primeiro; pode ser só o começo da pasta
  final int total, bytes; // itens e tamanho da pasta inteira
  final Set<String> selected;
  final void Function(AnalysisItem) onTap, onLongPress;
  final void Function(int firstIndex) onRest; // tocou no bloco dos menores

  /// Quantos itens ganham bloco próprio numa área [size], e os retângulos. Se houver menores, o último é o deles:
  /// uma faixa embaixo, proporcional, mas nunca baixa demais para ler.
  static (int, List<Rectangle<double>>) layout(List<int> sizes, int bytes, Size size) {
    var shown = min(sizes.where((s) => s > 0).length, _maxBlocks);
    while (shown > 0) {
      final rest = bytes - sizes.take(shown).fold<int>(0, (a, b) => a + b);
      final strip = rest > 0 ? max(_minBlock.height, size.height * rest / bytes) : 0.0;
      final rects = squarify([
        for (final s in sizes.take(shown)) s.toDouble(),
      ], Rectangle(0, 0, size.width, max(0, size.height - strip)));
      final legible = rects.every((r) => r.width >= _minBlock.width && r.height >= _minBlock.height);
      if (legible || shown == 1) {
        return (shown, [...rects, if (rest > 0) Rectangle(0, size.height - strip, size.width, strip)]);
      }
      shown--;
    }
    return (0, const []);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final sizes = [for (final e in entries) e.item.size];
      final (shown, rects) = layout(sizes, bytes, c.biggest);
      final rest = bytes - sizes.take(shown).fold<int>(0, (a, b) => a + b);
      return Stack(
        children: [
          for (final (i, r) in rects.indexed)
            Positioned(
              left: r.left,
              top: r.top,
              width: r.width,
              height: r.height,
              child: i < shown ? _item(context, entries[i]) : _rest(context, shown, rest),
            ),
        ],
      );
    },
  );

  Widget _item(BuildContext context, SizedEntry e) => _Block(
    name: e.item.name,
    isDir: e.item.isDir,
    size: e.item.size,
    share: bytes > 0 ? e.item.size / bytes : 0,
    color: kindOf(e).color(Theme.of(context).brightness),
    selected: selected.contains(e.item.path),
    onTap: () => onTap(e.item),
    onLongPress: () => onLongPress(e.item),
  );

  Widget _rest(BuildContext context, int shown, int size) => _Block(
    name: context.l10n.analysisSmallerItems(total - shown),
    isDir: false,
    size: size,
    share: bytes > 0 ? size / bytes : 0,
    color: Theme.of(context).colorScheme.surfaceContainerHigh,
    selected: false,
    onTap: () => onRest(shown),
  );

  /// Cor do arquivo: o tipo dele. Da pasta: o tipo que mais ocupa dentro dela.
  static FileKind kindOf(SizedEntry e) => e.mainKind ?? FileKind.of(e.item.path);
}

class _Block extends StatelessWidget {
  const _Block({
    required this.name,
    required this.isDir,
    required this.size,
    required this.share,
    required this.color,
    required this.selected,
    required this.onTap,
    this.onLongPress,
  });
  final String name;
  final bool isDir, selected;
  final int size;
  final double share;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    // Texto escuro em blocos claros (ex.: amarelo no tema claro), branco nos demais.
    final ink = color.computeLuminance() > .38 ? const Color(0xDD000000) : Colors.white;
    final radius = BorderRadius.circular(10);
    return Padding(
      padding: const EdgeInsets.all(1.5), // respiro entre blocos
      child: Semantics(
        selected: selected,
        child: Material(
          color: color,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: selected ? BorderSide(color: ink, width: 3) : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 6, 4),
              child: LayoutBuilder(
                builder: (context, c) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(
                      child: Row(
                        children: [
                          if ((isDir || selected) && c.maxWidth > 70)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: LineIcon(
                                selected ? Icons.check_circle_rounded : Icons.folder_rounded,
                                size: 14,
                                color: ink,
                              ),
                            ),
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (c.maxHeight > 32)
                      Text(
                        c.maxWidth > 96 ? '${formatBytes(size)} · ${formatPercent(share)}' : formatBytes(size),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: ink.withValues(alpha: .85), fontSize: 11.5),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cores presentes nos blocos.
class TreemapLegend extends StatelessWidget {
  const TreemapLegend({super.key, required this.entries});
  final List<SizedEntry> entries;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final kinds = {for (final e in entries.take(12)) Treemap.kindOf(e)};
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        for (final k in kinds)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: k.color(b), borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: 6),
              Text(k.label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
      ],
    );
  }
}
