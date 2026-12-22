import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import 'widgets/line_icon.dart';

const _nexaBlue = Color(0xFF6CB4FF);

/// "Cor do app" (sem cores do papel de parede): a primeira é o azul do Nexa, padrão.
const seedChoices = [
  ('Nexa', _nexaBlue),
  ('Verde-água', Color(0xFF00897B)),
  ('Verde', Color(0xFF43A047)),
  ('Âmbar', Color(0xFFF9A825)),
  ('Laranja', Color(0xFFF4511E)),
  ('Rosa', Color(0xFFD81B60)),
  ('Roxo', Color(0xFF8E24AA)),
];

/// Esquema da "Cor do app". O azul do Nexa sai exato, e não no tom que o Material calcularia a partir dele;
/// no claro ele escurece, porque o azul suave some no fundo branco.
ColorScheme appScheme(Color seed, Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
  if (seed != _nexaBlue) {
    // As outras cores seguem a mesma receita: destaque claro sobre um fundo escuro da própria cor.
    if (brightness == Brightness.light) return scheme.copyWith(outlineVariant: const Color(0xFFDDE1E8));
    final deep = Color.alphaBlend(scheme.primary.withValues(alpha: .2), const Color(0xFF0A0A0A));
    return scheme.copyWith(
      onPrimary: const Color(0xFF0A0A0A),
      primaryContainer: deep,
      onPrimaryContainer: scheme.primary,
      secondaryContainer: deep,
      onSecondaryContainer: scheme.primary,
    );
  }
  return brightness == Brightness.dark
      ? scheme.copyWith(
          primary: _nexaBlue,
          onPrimary: const Color(0xFF0A0A0A),
          primaryContainer: const Color(0xFF12263D),
          onPrimaryContainer: _nexaBlue,
          secondaryContainer: const Color(0xFF12263D),
          onSecondaryContainer: _nexaBlue,
        )
      : scheme.copyWith(
          primary: const Color(0xFF1A66B8),
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFFDCEBFB),
          onPrimaryContainer: const Color(0xFF0F4680),
          secondaryContainer: const Color(0xFFDCEBFB),
          onSecondaryContainer: const Color(0xFF0F4680),
          outlineVariant: const Color(0xFFDDE1E8),
        );
}

/// Superfícies neutras do tema escuro, iguais para qualquer cor de destaque. Com [oled] o fundo é preto puro:
/// pixel preto fica apagado e não gasta bateria.
ColorScheme darkSurfaces(ColorScheme dark, {required bool oled}) {
  final ground = oled ? Colors.black : const Color(0xFF0A0A0A);
  return dark.copyWith(
    surface: ground,
    surfaceContainerLowest: ground,
    surfaceContainerLow: const Color(0xFF101010),
    surfaceContainer: const Color(0xFF101010),
    surfaceContainerHigh: const Color(0xFF151515),
    surfaceContainerHighest: const Color(0xFF262626),
    outlineVariant: const Color(0xFF262626),
    error: const Color(0xFFF87171),
    onSurface: const Color(0xFFF2F2F2),
    onSurfaceVariant: const Color(0xFFA3A3A3),
  );
}

/// O que a pessoa escolhe em Aparência além das cores. Vai dentro do tema: mudar aqui redesenha as telas na hora.
@immutable
class NexaStyle extends ThemeExtension<NexaStyle> {
  const NexaStyle({this.icons = IconShape.square, this.folders = FolderTint.blue, this.fixedBar = false});
  NexaStyle.of(Settings s) : this(icons: s.iconShape, folders: s.folderTint, fixedBar: s.fixedBar);

  final IconShape icons;
  final FolderTint folders;
  final bool fixedBar;

  static NexaStyle from(BuildContext context) => Theme.of(context).extension<NexaStyle>() ?? const NexaStyle();

  /// Fundo de um ícone de [size] na cor dele, e a cor do traço por cima.
  (BoxDecoration, Color) badge(Color color, double size, Brightness brightness) {
    final corner = BorderRadius.circular(size * .29);
    switch (icons) {
      case IconShape.square:
        return (BoxDecoration(color: color, borderRadius: corner), Colors.white);
      case IconShape.circle:
        return (BoxDecoration(color: color, shape: BoxShape.circle), Colors.white);
      case IconShape.outline:
        // Clareia no escuro e fecha no claro: o traço fino precisa de contraste com o fundo.
        final ink = brightness == Brightness.dark
            ? Color.lerp(color, Colors.white, .2)!
            : Color.lerp(color, Colors.black, .2)!;
        return (
          BoxDecoration(
            border: Border.all(color: ink, width: 1.5),
            borderRadius: corner,
          ),
          ink,
        );
    }
  }

  /// Fundo, frente e emblema das pastas.
  (Color, Color, Color) folder(ColorScheme scheme) => switch (folders) {
    FolderTint.blue => (const Color(0xFF1E4F8A), const Color(0xFF6CB4FF), const Color(0xFF12263D)),
    FolderTint.yellow => (const Color(0xFFD9952A), const Color(0xFFF5BF4F), const Color(0xFF5A3A08)),
    FolderTint.accent => (
      Color.lerp(scheme.primary, Colors.black, .5)!,
      scheme.primary,
      scheme.primary.computeLuminance() > .25 ? Color.lerp(scheme.primary, Colors.black, .8)! : Colors.white,
    ),
  };

  @override
  NexaStyle copyWith({IconShape? icons, FolderTint? folders, bool? fixedBar}) =>
      NexaStyle(icons: icons ?? this.icons, folders: folders ?? this.folders, fixedBar: fixedBar ?? this.fixedBar);

  @override
  NexaStyle lerp(NexaStyle? other, double t) => t < .5 ? this : other ?? this;

  @override
  bool operator ==(Object other) =>
      other is NexaStyle && other.icons == icons && other.folders == folders && other.fixedBar == fixedBar;

  @override
  int get hashCode => Object.hash(icons, folders, fixedBar);
}

ThemeData buildTheme(ColorScheme scheme, {NexaStyle style = const NexaStyle()}) {
  final radius = BorderRadius.circular(16);
  final button = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  final raised = scheme.brightness == Brightness.dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLowest;
  return ThemeData(
    useMaterial3: true,
    extensions: [style],
    colorScheme: scheme,
    fontFamily: 'Inter',
    // O Material espaça as letras; o desenho, não.
    typography: Typography.material2021(
      colorScheme: scheme,
      englishLike: Typography.englishLike2021.apply(letterSpacingFactor: 0),
      dense: Typography.dense2021.apply(letterSpacingFactor: 0),
      tall: Typography.tall2021.apply(letterSpacingFactor: 0),
    ),
    scaffoldBackgroundColor: scheme.surface,
    visualDensity: VisualDensity.standard,
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const LineIcon(Icons.arrow_back_rounded, size: 22),
      closeButtonIconBuilder: (_) => const LineIcon(Icons.close_rounded, size: 22),
    ),
    appBarTheme: AppBarTheme(
      titleSpacing: 4,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      actionsIconTheme: IconThemeData(color: scheme.onSurface),
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      // No escuro, o tom "Low" quase some no fundo: usa um degrau acima.
      color: scheme.brightness == Brightness.dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.secondaryContainer,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.secondaryContainer,
    ),
    // Polegar largo e nunca minúsculo: dá para segurar e arrastar mesmo em listas de milhares de itens.
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(8),
      radius: const Radius.circular(8),
      minThumbLength: 64,
      crossAxisMargin: 3,
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.dragged) ? scheme.primary : scheme.onSurfaceVariant.withValues(alpha: .55),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: raised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    chipTheme: ChipThemeData(
      color: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? scheme.secondaryContainer : scheme.surfaceContainerHigh,
      ),
      side: BorderSide(color: scheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    // Avisos, menus e diálogos: a mesma superfície cinza com linha fina dos cartões.
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: raised,
      contentTextStyle: TextStyle(fontFamily: 'Inter', fontSize: 13.5, color: scheme.onSurface),
      actionTextColor: scheme.primary,
      closeIconColor: scheme.onSurfaceVariant,
      insetPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: button)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: button)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(shape: button)),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: button)),
    checkboxTheme: CheckboxThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5))),
    popupMenuTheme: PopupMenuThemeData(
      color: raised,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearTrackColor: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
    ),
  );
}
