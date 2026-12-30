import 'dart:io';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/file_kinds.dart';
import '../core/home_widget.dart';
import '../core/photo_android.dart';
import '../l10n/l10n.dart';
import 'quick_tiles_page.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/folder_icon.dart';
import 'widgets/line_icon.dart';

/// Aparência: tema, cor, ícones, pastas, barra de baixo e densidade da lista, com uma prévia que muda na hora.
/// São poucas opções de propósito, e o padrão de todas é o visual do Nexa.
class AppearanceSection extends StatelessWidget {
  const AppearanceSection(this.s, {super.key});
  final Settings s;

  // Android 12+ entrega a paleta do papel de parede; antes disso (e no computador) a opção não aparece.
  static final Future<bool> _wallpaper = Platform.isAndroid
      ? DynamicColorPlugin.getCorePalette().then((p) => p != null, onError: (Object _) => false)
      : Future.value(false);

  static final Future<bool> _canPin = HomeWidget.canPin();

  static void _set(Settings s) => AppState.instance.updateSettings(s);

  /// Só o que esta tela muda volta ao padrão.
  static Settings reset(Settings s) {
    const d = Settings();
    return s.copyWith(
      themeMode: d.themeMode,
      oled: d.oled,
      simple: d.simple,
      dynamicColor: d.dynamicColor,
      seedColor: d.seedColor,
      iconShape: d.iconShape,
      folderTint: d.folderTint,
      fixedBar: d.fixedBar,
      viewMode: s.viewMode == ViewMode.compact ? d.viewMode : s.viewMode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final theme = s.themeMode == ThemeMode.dark && s.oled ? 'oled' : s.themeMode.name;
    Widget badge(IconShape shape) {
      final (box, ink) = NexaStyle(icons: shape).badge(FileKind.image.accent, 40, Theme.of(context).brightness);
      return Container(
        width: 40,
        height: 40,
        decoration: box,
        child: Center(child: LineIcon(Icons.photo_rounded, size: 20, color: ink)),
      );
    }

    Widget folder(FolderTint tint) => Theme(
      data: Theme.of(context).copyWith(extensions: [NexaStyle(folders: tint)]),
      child: const FolderIcon(size: 44),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Preview(),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: LineIcon(Icons.text_increase_rounded, color: scheme.primary),
          title: Text(l.simpleTitle),
          subtitle: Text(l.simpleHint),
          value: s.simple,
          onChanged: (on) {
            _set(s.copyWith(simple: on));
            Nav.instance.value = Nav.home;
          },
        ),
        SectionHeader(l.commonTheme),
        _Options([
          for (final (id, label, ground, card) in [
            ('dark', l.commonThemeDark, const Color(0xFF0A0A0A), const Color(0xFF262626)),
            ('light', l.commonThemeLight, const Color(0xFFF8F9FD), const Color(0xFFDDE1E8)),
            ('oled', l.commonThemeOled, Colors.black, const Color(0xFF151515)),
            ('system', l.appearanceThemeAuto, null, const Color(0xFF7F858E)),
          ])
            _Option(
              label: label,
              selected: theme == id,
              onTap: () => _set(switch (id) {
                'oled' => s.copyWith(themeMode: ThemeMode.dark, oled: true),
                'dark' => s.copyWith(themeMode: ThemeMode.dark, oled: false),
                'light' => s.copyWith(themeMode: ThemeMode.light),
                _ => s.copyWith(themeMode: ThemeMode.system),
              }),
              child: _ThemeSample(ground, card, scheme.primary),
            ),
        ]),
        if (theme == 'oled' || theme == 'system')
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              theme == 'oled'
                  ? l.commonThemeOledHint
                  : s.oled
                  ? l.commonThemeSystemHintOled
                  : l.commonThemeSystemHintGray,
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
          ),
        SectionHeader(l.commonAppColor),
        FutureBuilder<bool>(
          future: _wallpaper,
          builder: (context, snap) {
            final wallpaper = snap.data ?? false;
            final dynamicOn = wallpaper && s.dynamicColor;
            return Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final (name, color) in seedChoices)
                  _Dot(
                    label: _seedLabel(l, name),
                    color: color,
                    selected: !dynamicOn && s.seedColor == color.toARGB32(),
                    onTap: () => _set(s.copyWith(seedColor: color.toARGB32(), dynamicColor: false)),
                  ),
                if (wallpaper)
                  _Dot(
                    label: l.settingsDynamicColor,
                    icon: Icons.wallpaper_rounded,
                    selected: dynamicOn,
                    onTap: () => _set(s.copyWith(dynamicColor: true)),
                  ),
              ],
            );
          },
        ),
        SectionHeader(l.appearanceIcons),
        _Options([
          for (final (shape, label) in [
            (IconShape.square, l.appearanceIconsSquare),
            (IconShape.circle, l.appearanceIconsCircle),
            (IconShape.outline, l.appearanceIconsOutline),
          ])
            _Option(
              label: label,
              selected: s.iconShape == shape,
              onTap: () => _set(s.copyWith(iconShape: shape)),
              child: badge(shape),
            ),
        ]),
        SectionHeader(l.appearanceFolders),
        _Options([
          for (final (tint, label) in [
            (FolderTint.blue, l.appearanceFoldersBlue),
            (FolderTint.yellow, l.appearanceFoldersYellow),
            (FolderTint.accent, l.commonAppColor),
          ])
            _Option(
              label: label,
              selected: s.folderTint == tint,
              onTap: () => _set(s.copyWith(folderTint: tint)),
              child: folder(tint),
            ),
        ]),
        // Em tela larga a navegação fica na lateral.
        if (MediaQuery.sizeOf(context).width < 840) ...[
          SectionHeader(l.appearanceBar),
          _Options([
            for (final (fixed, label) in [(false, l.appearanceBarFloating), (true, l.appearanceBarFixed)])
              _Option(
                label: label,
                selected: s.fixedBar == fixed,
                onTap: () => _set(s.copyWith(fixedBar: fixed)),
                child: _BarSample(fixed: fixed),
              ),
          ]),
        ],
        SectionHeader(l.appearanceDensity),
        _Options([
          for (final (mode, label) in [
            (ViewMode.list, l.appearanceDensityNormal),
            (ViewMode.compact, l.appearanceDensityCompact),
          ])
            _Option(
              label: label,
              selected: s.viewMode == mode,
              onTap: () => _set(s.copyWith(viewMode: mode)),
              child: _ListSample(compact: mode == ViewMode.compact),
            ),
        ]),
        FutureBuilder<bool>(
          future: _canPin,
          builder: (context, snap) => snap.data != true
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(l.appearanceWidget),
                    LineRow(
                      icon: LineIcon(Icons.widgets_rounded, size: 22, color: scheme.primary),
                      title: l.appearanceWidgetAdd,
                      subtitle: l.appearanceWidgetHint,
                      onTap: HomeWidget.pin,
                    ),
                    LineRow(
                      icon: LineIcon(Icons.photo_rounded, size: 22, color: scheme.primary),
                      title: l.photoWidgetAdd,
                      subtitle: l.photoWidgetHint,
                      onTap: PhotoWidget.pin,
                    ),
                  ],
                ),
        ),
        if (Platform.isAndroid) ...[
          SectionHeader(l.tilesTitle),
          LineRow(
            icon: LineIcon(Icons.dashboard_customize_rounded, size: 22, color: scheme.primary),
            title: l.tilesRow,
            subtitle: l.tilesRowHint,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const QuickTilesPage())),
          ),
        ],
        const SizedBox(height: 20),
        TextButton(onPressed: () => _set(reset(s)), child: Text(l.appearanceReset)),
      ],
    );
  }
}

/// [seedChoices] guarda o nome em português como id; aqui vira o texto do idioma atual.
String _seedLabel(AppLocalizations l, String name) => switch (name) {
  'Verde-água' => l.commonSeedTeal,
  'Verde' => l.commonSeedGreen,
  'Âmbar' => l.commonSeedAmber,
  'Laranja' => l.commonSeedOrange,
  'Rosa' => l.commonSeedPink,
  'Roxo' => l.commonSeedPurple,
  _ => l.appearanceNexaBlue,
};

/// Um pedaço do app com as escolhas atuais: pasta, arquivos e a aba aberta.
class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const FolderIcon(size: 48, emblem: Icons.photo_camera_rounded),
              const SizedBox(width: 10),
              IconBadge(Icons.photo_rounded, FileKind.image.accent),
              const SizedBox(width: 10),
              IconBadge(Icons.music_note_rounded, FileKind.audio.accent),
              const Spacer(),
              Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(18)),
                child: Center(child: LineIcon(Icons.home_rounded, size: 20, color: scheme.onSecondaryContainer)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opções lado a lado, todas da mesma largura; com letra grande, duas por linha.
class _Options extends StatelessWidget {
  const _Options(this.items);
  final List<Widget> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = largeText(context) ? 2 : items.length;
      final width = ((box.maxWidth - 8 * (columns - 1)) / columns).floorToDouble();
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final i in items) SizedBox(width: width, child: i)],
      );
    },
  );
}

class _Option extends StatelessWidget {
  const _Option({required this.label, required this.selected, required this.onTap, required this.child});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
            child: Column(
              children: [
                SizedBox(height: 44, child: Center(child: child)),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bolinha de "Cor do app" dentro de um alvo de 48.
class _Dot extends StatelessWidget {
  const _Dot({required this.label, required this.selected, required this.onTap, this.color, this.icon});
  final String label;
  final Color? color;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = color ?? scheme.surfaceContainerHighest;
    final ink = fill.computeLuminance() > .4 ? const Color(0xFF0A0A0A) : Colors.white;
    return Semantics(
      selected: selected,
      button: true,
      label: context.l10n.commonAppColorSemantics(label),
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: label,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: selected ? scheme.onSurface : Colors.transparent, width: 2),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
              child: selected || icon != null
                  ? Center(
                      child: LineIcon(
                        icon ?? Icons.check_rounded,
                        size: 18,
                        stroke: icon == null ? 2.6 : 1.8,
                        color: ink,
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Miniatura de tela: fundo, uma linha de texto e o destaque. [ground] nulo = automático, metade de cada.
class _ThemeSample extends StatelessWidget {
  const _ThemeSample(this.ground, this.card, this.accent);
  final Color? ground;
  final Color card;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    Widget line(double width, Color color) => Container(
      width: width,
      height: 5,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
    );
    return Container(
      width: 56,
      height: 42,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: ground,
        gradient: ground == null
            ? const LinearGradient(
                colors: [Color(0xFF0A0A0A), Color(0xFF0A0A0A), Color(0xFFF8F9FD), Color(0xFFF8F9FD)],
                stops: [0, .5, .5, 1],
              )
            : null,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [line(32, card), line(20, accent)],
      ),
    );
  }
}

class _BarSample extends StatelessWidget {
  const _BarSample({required this.fixed});
  final bool fixed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 110,
      height: 42,
      alignment: Alignment.bottomCenter,
      padding: fixed ? EdgeInsets.zero : const EdgeInsets.fromLTRB(6, 0, 6, 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Container(
        height: 18,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(fixed ? 0 : 7),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 26,
              height: 10,
              decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(5)),
            ),
            for (var i = 0; i < 3; i++)
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: scheme.onSurfaceVariant, shape: BoxShape.circle),
              ),
          ],
        ),
      ),
    );
  }
}

class _ListSample extends StatelessWidget {
  const _ListSample({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget line(double width, Color color) => Container(
      width: width,
      height: 3,
      margin: const EdgeInsets.symmetric(vertical: 1.5),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
    );
    final box = compact ? 8.0 : 14.0;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (var i = 0; i < (compact ? 4 : 2); i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: box,
                height: box,
                decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(box * .29)),
              ),
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [line(54, scheme.onSurface), if (!compact) line(34, scheme.onSurfaceVariant)],
              ),
            ],
          ),
      ],
    );
  }
}
