import 'package:material_ui/material_ui.dart';

import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/search_filter.dart';
import '../../core/tags.dart';
import '../../l10n/l10n.dart';
import '../tags/tag_widgets.dart';
import '../widgets/line_icon.dart';

const _mb = 1024 * 1024;

/// Fileira de chips da busca avançada (como no ES): tipo, tamanho e data de modificação.
class SearchFilterBar extends StatelessWidget {
  const SearchFilterBar({super.key, required this.filter, required this.onChanged});
  final SearchFilter filter;
  final ValueChanged<SearchFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final f = filter;
    final kind = f.kind, tag = f.tag == null ? null : Tags.instance.byId(f.tag!);
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          _chip(
            context,
            icon: Icons.sell_rounded,
            avatar: tag == null ? null : TagDot(tag.color, size: 12),
            label: tag?.name ?? context.l10n.tag,
            active: tag != null,
            onTap: () => _pickTag(context),
          ),
          _chip(
            context,
            icon: kind?.icon ?? Icons.category_rounded,
            label: kind?.label ?? context.l10n.analysisType,
            active: kind != null,
            onTap: () => _pickKind(context),
          ),
          _chip(
            context,
            icon: Icons.straighten_rounded,
            label: _sizeLabel(f) ?? context.l10n.size,
            active: f.minBytes != null || f.maxBytes != null,
            onTap: () => _pickSize(context),
          ),
          _chip(
            context,
            icon: Icons.event_rounded,
            label: f.modified == ModifiedWithin.any ? context.l10n.analysisModified : f.modified.label,
            active: f.modified != ModifiedWithin.any,
            onTap: () => _pickModified(context),
          ),
          if (!f.isEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: TextButton(onPressed: () => onChanged(const SearchFilter()), child: Text(context.l10n.clear)),
            ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
    Widget? avatar,
  }) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: FilterChip(
      avatar: avatar == null ? LineIcon(icon, size: 18) : Center(child: avatar),
      label: Text(label),
      selected: active,
      showCheckmark: false,
      onSelected: (_) => onTap(),
    ),
  );

  static String? _sizeLabel(SearchFilter f) => switch ((f.minBytes, f.maxBytes)) {
    (null, null) => null,
    (final min?, null) => '≥ ${formatBytes(min)}',
    (null, final max?) => '≤ ${formatBytes(max)}',
    (final min?, final max?) => '${formatBytes(min)}–${formatBytes(max)}',
  };

  Future<void> _pickTag(BuildContext context) async {
    final picked = await showModalBottomSheet<(int?,)>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const LineIcon(Icons.clear_all_rounded),
                title: Text(context.l10n.tagAny),
                selected: filter.tag == null,
                onTap: () => Navigator.pop(ctx, (null,)),
              ),
              for (final t in Tags.instance.all)
                ListTile(
                  leading: SizedBox(width: 24, child: Center(child: TagDot(t.color, size: 18))),
                  title: Text(t.name),
                  subtitle: Text(context.l10n.nItems(Tags.instance.count(t.id))),
                  selected: filter.tag == t.id,
                  onTap: () => Navigator.pop(ctx, (t.id,)),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked.$1 == filter.tag) return;
    onChanged(filter.copyWith(tag: () => picked.$1));
  }

  Future<void> _pickKind(BuildContext context) async {
    // Registro (tipo,): fechar arrastando devolve null, diferente de escolher "Qualquer tipo".
    final picked = await showModalBottomSheet<(FileKind?,)>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const LineIcon(Icons.clear_all_rounded),
                title: Text(context.l10n.analysisAnyType),
                selected: filter.kind == null,
                onTap: () => Navigator.pop(ctx, (null,)),
              ),
              for (final k in FileKind.values)
                ListTile(
                  leading: LineIcon(k.icon, color: k.accent),
                  title: Text(k.label),
                  selected: filter.kind == k,
                  onTap: () => Navigator.pop(ctx, (k,)),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked.$1 == filter.kind) return;
    onChanged(filter.copyWith(kind: () => picked.$1));
  }

  Future<void> _pickModified(BuildContext context) async {
    final picked = await showModalBottomSheet<ModifiedWithin>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in ModifiedWithin.values)
              ListTile(
                leading: LineIcon(
                  m == filter.modified ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                ),
                title: Text(m.label),
                selected: m == filter.modified,
                onTap: () => Navigator.pop(ctx, m),
              ),
          ],
        ),
      ),
    );
    if (picked != null) onChanged(filter.copyWith(modified: picked));
  }

  Future<void> _pickSize(BuildContext context) async {
    String mbText(int? b) => b == null ? '' : (b / _mb).toStringAsFixed(b % _mb == 0 ? 0 : 1);
    final min = TextEditingController(text: mbText(filter.minBytes));
    final max = TextEditingController(text: mbText(filter.maxBytes));
    int? parse(String t) {
      final v = double.tryParse(t.trim().replaceAll(',', '.'));
      return v == null || v < 0 ? null : (v * _mb).round();
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.size),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: min,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: context.l10n.analysisMinMb, hintText: context.l10n.analysisNoMin),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: max,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: context.l10n.analysisMaxMb, hintText: context.l10n.analysisNoMax),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(context.l10n.analysisApply)),
        ],
      ),
    );
    final lo = parse(min.text), hi = parse(max.text);
    min.dispose();
    max.dispose();
    if (ok != true) return;
    // Digitou ao contrário: troca em vez de não achar nada.
    final swap = lo != null && hi != null && lo > hi;
    onChanged(filter.copyWith(minBytes: () => swap ? hi : lo, maxBytes: () => swap ? lo : hi));
  }
}
