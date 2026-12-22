import 'package:material_ui/material_ui.dart';
import 'package:pro_video_editor/pro_video_editor.dart' show ClipTransitionType;

import '../../../core/timeline.dart';
import '../../../l10n/l10n.dart';
import '../../widgets/line_icon.dart';

Future<T?> _sheet<T>(BuildContext context, String title, List<Widget> Function(BuildContext, StateSetter) body) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 14),
                ...body(ctx, setState),
              ],
            ),
          ),
        ),
      ),
    );

Widget _chips<T>(Map<T, String> options, T current, ValueChanged<T> onPick) => Wrap(
  spacing: 8,
  runSpacing: 8,
  children: [
    for (final o in options.entries)
      ChoiceChip(label: Text(o.value), selected: o.key == current, onSelected: (_) => onPick(o.key)),
  ],
);

/// Uma opção entre várias; tocar já escolhe.
Future<T?> pickChoice<T>(BuildContext context, String title, T current, Map<T, String> options) =>
    _sheet<T>(context, title, (ctx, _) => [_chips(options, current, (v) => Navigator.pop(ctx, v))]);

/// Volume e, para músicas ([duck] não nulo), se ela abaixa quando há som nos vídeos.
Future<(double, bool)?> pickVolume(BuildContext context, double volume, {bool? duck}) {
  var v = volume;
  var d = duck ?? false;
  return _sheet(context, context.l10n.timelineVolume, (ctx, setState) {
    final l = ctx.l10n;
    return [
      Row(
        children: [
          LineIcon(v == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded),
          Expanded(
            child: Slider(
              value: v.clamp(0, 1),
              divisions: 20,
              label: '${(v * 100).round()}%',
              onChanged: (x) => setState(() => v = x),
            ),
          ),
          SizedBox(width: 48, child: Text('${(v * 100).round()}%', textAlign: TextAlign.end)),
        ],
      ),
      if (duck != null)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.timelineDuck),
          subtitle: Text(l.timelineDuckHint),
          value: d,
          onChanged: (x) => setState(() => d = x),
        ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: () => Navigator.pop(ctx, (v, d)), child: Text(l.ok)),
      ),
    ];
  });
}

/// Passagem entre dois trechos; (null,) = corte seco.
Future<(Passage?,)?> pickPassage(BuildContext context, Passage? current) {
  var type = current?.type;
  var length = current?.length ?? const Duration(milliseconds: 500);
  return _sheet(context, context.l10n.timelineTransition, (ctx, setState) {
    final l = ctx.l10n;
    final picked = type;
    return [
      _chips<ClipTransitionType?>(
        {
          null: l.timelineTransitionNone,
          ClipTransitionType.dissolve: l.timelineTransitionDissolve,
          ClipTransitionType.fadeToBlack: l.timelineTransitionBlack,
          ClipTransitionType.fadeToWhite: l.timelineTransitionWhite,
          ClipTransitionType.slide: l.timelineTransitionSlide,
          ClipTransitionType.push: l.timelineTransitionPush,
          ClipTransitionType.wipe: l.timelineTransitionWipe,
          ClipTransitionType.zoomIn: l.timelineTransitionZoomIn,
          ClipTransitionType.zoomOut: l.timelineTransitionZoomOut,
          ClipTransitionType.spin: l.timelineTransitionSpin,
          ClipTransitionType.blur: l.timelineTransitionBlur,
          ClipTransitionType.iris: l.timelineTransitionCircle,
        },
        picked,
        (v) => setState(() => type = v),
      ),
      if (picked != null) ...[
        const SizedBox(height: 16),
        Text(l.timelineTransitionLength),
        const SizedBox(height: 8),
        _chips(
          {
            for (final ms in const [300, 500, 1000, 1500]) Duration(milliseconds: ms): '${ms / 1000}s',
          },
          length,
          (v) => setState(() => length = v),
        ),
        const SizedBox(height: 12),
        Text(l.timelineTransitionHint, style: Theme.of(ctx).textTheme.bodySmall),
      ],
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => Navigator.pop(ctx, (picked == null ? null : (type: picked, length: length),)),
          child: Text(l.ok),
        ),
      ),
    ];
  });
}
