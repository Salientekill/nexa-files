import 'dart:io';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../l10n/l10n.dart';
import '../theme.dart';
import 'line_icon.dart';

/// Tema escolhido por miniaturas; o preto OLED é uma opção de primeira classe (economiza bateria).
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, required this.settings});
  final Settings settings;

  static const _options = [
    ('system', Icons.brightness_auto_rounded, Color(0xFF55585F), Color(0xFF8A8F98)),
    ('light', Icons.light_mode_rounded, Color(0xFFF4F5F8), Color(0xFFDDE0E6)),
    ('dark', Icons.dark_mode_rounded, Color(0xFF1C1D22), Color(0xFF30323A)),
    ('oled', Icons.battery_saver_rounded, Colors.black, Color(0xFF1A1A1A)),
  ];

  static String _label(AppLocalizations l, String id) => switch (id) {
    'light' => l.commonThemeLight,
    'dark' => l.commonThemeDark,
    'oled' => l.commonThemeOled,
    _ => l.commonThemeSystem,
  };

  // Android 12+ entrega a paleta do papel de parede; antes disso (e no Windows) vale a "Cor do app".
  static final Future<bool> _wallpaperColors = Platform.isAndroid
      ? DynamicColorPlugin.getCorePalette().then((p) => p != null, onError: (Object _) => false)
      : Future.value(false);

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final l = context.l10n;
    final current = s.themeMode == ThemeMode.dark && s.oled ? 'oled' : s.themeMode.name;
    void pick(String id) => AppState.instance.updateSettings(switch (id) {
      'oled' => s.copyWith(themeMode: ThemeMode.dark, oled: true),
      'dark' => s.copyWith(themeMode: ThemeMode.dark, oled: false),
      'light' => s.copyWith(themeMode: ThemeMode.light),
      _ => s.copyWith(themeMode: ThemeMode.system),
    });
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Text(l.commonTheme, style: Theme.of(context).textTheme.titleSmall),
            ),
            Row(
              children: [
                for (final (id, icon, bg, card) in _options)
                  Expanded(
                    child: _Swatch(
                      label: _label(l, id),
                      icon: icon,
                      background: bg,
                      card: card,
                      selected: current == id,
                      onTap: () => pick(id),
                    ),
                  ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: current == 'oled' || current == 'system'
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                      child: Text(
                        current == 'oled'
                            ? l.commonThemeOledHint
                            : s.oled
                            ? l.commonThemeSystemHintOled
                            : l.commonThemeSystemHintGray,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            FutureBuilder<bool>(
              future: _wallpaperColors,
              builder: (_, snap) => snap.data == false || (snap.hasData && !s.dynamicColor)
                  ? _SeedRow(settings: s)
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bolinhas de "Cor do app" (ES "Tema"): a cor base do esquema quando não há cores do papel de parede.
class _SeedRow extends StatelessWidget {
  const _SeedRow({required this.settings});
  final Settings settings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.commonAppColor, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (name, color) in seedChoices)
                Semantics(
                  selected: settings.seedColor == color.toARGB32(),
                  button: true,
                  label: context.l10n.commonAppColorSemantics(_seedLabel(context.l10n, name)),
                  excludeSemantics: true,
                  child: Tooltip(
                    message: _seedLabel(context.l10n, name),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => AppState.instance.updateSettings(settings.copyWith(seedColor: color.toARGB32())),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: settings.seedColor == color.toARGB32() ? scheme.onSurface : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: settings.seedColor == color.toARGB32()
                            ? const LineIcon(Icons.check_rounded, color: Colors.white, size: 20)
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// [seedChoices] guarda o nome em português como id; aqui vira o texto do idioma atual.
String _seedLabel(AppLocalizations l, String name) => switch (name) {
  'Indigo' => l.commonSeedIndigo,
  'Azul' => l.commonSeedBlue,
  'Verde-água' => l.commonSeedTeal,
  'Verde' => l.commonSeedGreen,
  'Âmbar' => l.commonSeedAmber,
  'Laranja' => l.commonSeedOrange,
  'Rosa' => l.commonSeedPink,
  'Roxo' => l.commonSeedPurple,
  _ => name,
};

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.label,
    required this.icon,
    required this.background,
    required this.card,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final Color background;
  final Color card;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = background.computeLuminance() > .5 ? Colors.black87 : Colors.white;
    return Semantics(
      selected: selected,
      button: true,
      label: context.l10n.commonThemeSemantics(label),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                height: 80,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? scheme.primary : scheme.outlineVariant,
                    width: selected ? 2.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LineIcon(icon, size: 18, color: ink),
                    const Spacer(),
                    Container(
                      height: 7,
                      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(4)),
                    ),
                    const SizedBox(height: 4),
                    FractionallySizedBox(
                      widthFactor: .55,
                      child: Container(
                        height: 7,
                        decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
