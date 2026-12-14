import 'package:material_ui/material_ui.dart';

/// "Cor do app" (sem cores do papel de parede): a primeira é o indigo da marca, padrão.
const seedChoices = [
  ('Indigo', Color(0xFF3D5AFE)),
  ('Azul', Color(0xFF1E88E5)),
  ('Verde-água', Color(0xFF00897B)),
  ('Verde', Color(0xFF43A047)),
  ('Âmbar', Color(0xFFF9A825)),
  ('Laranja', Color(0xFFF4511E)),
  ('Rosa', Color(0xFFD81B60)),
  ('Roxo', Color(0xFF8E24AA)),
];

/// Preto puro: em telas OLED/AMOLED pixel preto fica apagado e não gasta bateria. Os degraus de
/// superfície levam um toque da cor principal para os cards não virarem cinza morto sobre o preto.
ColorScheme oledScheme(ColorScheme dark) {
  Color step(int grey, double tint) =>
      Color.alphaBlend(dark.primary.withValues(alpha: tint), Color.fromARGB(255, grey, grey, grey));
  return dark.copyWith(
    surface: Colors.black,
    surfaceContainerLowest: Colors.black,
    surfaceContainerLow: step(8, .03),
    surfaceContainer: step(12, .04),
    surfaceContainerHigh: step(19, .05),
    surfaceContainerHighest: step(28, .06),
    outlineVariant: step(44, .05),
  );
}

ThemeData buildTheme(ColorScheme scheme) {
  final radius = BorderRadius.circular(20);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    visualDensity: VisualDensity.standard,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      // No escuro, o tom "Low" quase some no fundo: usa um degrau acima.
      color: scheme.brightness == Brightness.dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: radius),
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
    dialogTheme: DialogThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28))),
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
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearTrackColor: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
    ),
  );
}
