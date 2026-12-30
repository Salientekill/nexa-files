import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';

const subtitleColors = [0xFFFFFFFF, 0xFFFFEB3B, 0xFF80DEEA, 0xFFA5D6A7, 0xFFFFAB91, 0xFFF9A8D4];
const subtitleEdgeColors = [0xFF000000, 0xFFFFFFFF, 0xFF1E3A8A, 0xFF7F1D1D];

/// Letras que já vêm no aparelho: o primeiro nome é o do Android, os outros, os do Windows e do Linux.
const subtitleFonts = {
  '': <String>[],
  'serif': ['Georgia', 'DejaVu Serif'],
  'monospace': ['Consolas', 'DejaVu Sans Mono'],
  'sans-serif-condensed': ['Arial Narrow', 'DejaVu Sans Condensed'],
  'casual': ['Comic Sans MS', 'Comic Neue'],
};

String subtitleFontName(AppLocalizations l, String font) => switch (font) {
  'serif' => l.subFontSerif,
  'monospace' => l.subFontMono,
  'sans-serif-condensed' => l.subFontNarrow,
  'casual' => l.subFontHand,
  _ => l.subFontApp,
};

/// O texto da legenda com o estilo escolhido. É o mesmo no vídeo e no exemplo.
class SubtitleText extends StatelessWidget {
  const SubtitleText(this.text, {super.key, required this.settings, this.base = 18});
  final String text;
  final Settings settings;
  final double base;

  @override
  Widget build(BuildContext context) {
    final s = settings, size = base * s.subtitleScale;
    final style = TextStyle(
      fontSize: size,
      height: 1.25,
      fontFamily: s.subtitleFont.isEmpty ? null : s.subtitleFont,
      fontFamilyFallback: subtitleFonts[s.subtitleFont],
      fontWeight: s.subtitleBold ? FontWeight.w700 : FontWeight.w400,
    );
    final edge = switch (s.subtitleEdge) {
      SubtitleEdge.thin => .08,
      SubtitleEdge.medium => .15,
      SubtitleEdge.thick => .25,
      _ => 0.0,
    };
    final fill = Text(
      text,
      textAlign: TextAlign.center,
      style: style.copyWith(
        color: Color(s.subtitleColor),
        shadows: s.subtitleEdge == SubtitleEdge.shadow
            ? [
                Shadow(blurRadius: 4, color: Color(s.subtitleEdgeColor)),
                Shadow(blurRadius: 8, color: Color(s.subtitleEdgeColor)),
              ]
            : null,
      ),
    );
    final Widget label = edge == 0
        ? fill
        : Stack(
            children: [
              ExcludeSemantics(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: style.copyWith(
                    // Metade do traço fica por baixo da letra.
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeJoin = StrokeJoin.round
                      ..strokeWidth = max(1.5, size * edge)
                      ..color = Color(s.subtitleEdgeColor),
                  ),
                ),
              ),
              fill,
            ],
          );
    if (s.subtitleBack == 0) return label;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: s.subtitleBack / 100),
        borderRadius: BorderRadius.circular(4),
      ),
      child: label,
    );
  }
}

/// Estilo das legendas; vale para todos os vídeos. O exemplo tem altura fixa e o resto rola: com a letra grande, as
/// outras opções não saem do lugar.
Future<void> showSubtitleStyleSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => const SubtitleStyleSheet(),
);

class SubtitleStyleSheet extends StatelessWidget {
  const SubtitleStyleSheet({super.key});

  static const _divider = SizedBox(height: 16);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.instance,
    builder: (context, _) {
      final app = AppState.instance, s = app.settings, l = context.l10n;
      void set(Settings next) => app.updateSettings(next);
      final screen = MediaQuery.sizeOf(context);
      Widget title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
      );
      Widget chips<T>(Map<T, String> values, T value, void Function(T) pick) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final MapEntry(:key, value: name) in values.entries)
            ChoiceChip(label: Text(name), selected: key == value, showCheckmark: false, onSelected: (_) => pick(key)),
        ],
      );
      Widget colors(List<int> all, int value, void Function(int) pick) => Wrap(
        spacing: 6,
        children: [
          for (final c in all)
            Semantics(
              button: true,
              selected: c == value,
              label: '#${(c & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
              child: InkResponse(
                onTap: () => pick(c),
                radius: 26,
                child: Container(
                  width: 44,
                  height: 44,
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(c),
                    border: Border.all(color: Theme.of(context).colorScheme.outline),
                  ),
                  child: c == value
                      ? LineIcon(
                          Icons.check_rounded,
                          color: Color(c).computeLuminance() > .4 ? Colors.black : Colors.white,
                        )
                      : null,
                ),
              ),
            ),
        ],
      );
      final options = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.viewerSizePercent((s.subtitleScale * 100).round()),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Slider(
            value: s.subtitleScale.clamp(.6, 2.2),
            min: .6,
            max: 2.2,
            divisions: 16,
            onChanged: (v) => set(s.copyWith(subtitleScale: v)),
          ),
          title(l.subColor),
          colors(subtitleColors, s.subtitleColor, (c) => set(s.copyWith(subtitleColor: c))),
          _divider,
          title(l.subFont),
          chips({for (final f in subtitleFonts.keys) f: subtitleFontName(l, f)}, s.subtitleFont, (f) {
            set(s.copyWith(subtitleFont: f));
          }),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.subBold),
            value: s.subtitleBold,
            onChanged: (v) => set(s.copyWith(subtitleBold: v)),
          ),
          title(l.subEdge),
          chips(
            {
              SubtitleEdge.none: l.subEdgeNone,
              SubtitleEdge.shadow: l.subEdgeShadow,
              SubtitleEdge.thin: l.subEdgeThin,
              SubtitleEdge.medium: l.subEdgeMedium,
              SubtitleEdge.thick: l.subEdgeThick,
            },
            s.subtitleEdge,
            (e) => set(s.copyWith(subtitleEdge: e)),
          ),
          if (s.subtitleEdge != SubtitleEdge.none) ...[
            _divider,
            title(l.subEdgeColor),
            colors(subtitleEdgeColors, s.subtitleEdgeColor, (c) => set(s.copyWith(subtitleEdgeColor: c))),
          ],
          _divider,
          title(l.subBack),
          chips(
            {0: l.subBackNone, 30: l.subBackLight, 55: l.subBackDark, 100: l.subBackFull},
            s.subtitleBack,
            (v) => set(s.copyWith(subtitleBack: v)),
          ),
          _divider,
          title(l.subHeight),
          Slider(
            value: s.subtitleLift.clamp(0, 1),
            divisions: 10,
            semanticFormatterCallback: (v) => '${(v * 100).round()}%',
            onChanged: (v) => set(s.copyWith(subtitleLift: v)),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => set(resetSubtitleStyle(s)), child: Text(l.appearanceReset)),
          ),
        ],
      );
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: screen.height * .82),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                height: (18 * 2.2 * 1.25 + 24).clamp(0, screen.height * .28),
                margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  // Meio claro, meio escuro: mostra se a legenda aparece nos dois.
                  gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF475569), Color(0xFFE2E8F0)]),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SubtitleText(l.viewerSubtitleSample, settings: s),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), child: options),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Settings resetSubtitleStyle(Settings s) {
  const d = Settings();
  return s.copyWith(
    subtitleScale: d.subtitleScale,
    subtitleColor: d.subtitleColor,
    subtitleBack: d.subtitleBack,
    subtitleFont: d.subtitleFont,
    subtitleBold: d.subtitleBold,
    subtitleEdge: d.subtitleEdge,
    subtitleEdgeColor: d.subtitleEdgeColor,
    subtitleLift: d.subtitleLift,
  );
}
