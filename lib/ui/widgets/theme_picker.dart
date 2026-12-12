import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';

/// Tema escolhido por miniaturas; o preto OLED é uma opção de primeira classe (economiza bateria).
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, required this.settings});
  final Settings settings;

  static const _options = [
    ('system', 'Sistema', Icons.brightness_auto_rounded, Color(0xFF55585F), Color(0xFF8A8F98)),
    ('light', 'Claro', Icons.light_mode_rounded, Color(0xFFF4F5F8), Color(0xFFDDE0E6)),
    ('dark', 'Escuro', Icons.dark_mode_rounded, Color(0xFF1C1D22), Color(0xFF30323A)),
    ('oled', 'Preto OLED', Icons.battery_saver_rounded, Colors.black, Color(0xFF1A1A1A)),
  ];

  @override
  Widget build(BuildContext context) {
    final s = settings;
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
              child: Text('Tema', style: Theme.of(context).textTheme.titleSmall),
            ),
            Row(
              children: [
                for (final (id, label, icon, bg, card) in _options)
                  Expanded(
                    child: _Swatch(
                      label: label,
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
                            ? 'Em telas OLED/AMOLED, pixel preto fica apagado e gasta menos bateria.'
                            : 'Segue o aparelho; no modo escuro usa ${s.oled ? 'preto OLED' : 'cinza escuro'}.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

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
      label: 'Tema $label',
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
                    Icon(icon, size: 18, color: ink),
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
