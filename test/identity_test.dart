import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/appearance_section.dart';
import 'package:nexa_files/ui/theme.dart';
import 'package:nexa_files/ui/widgets/common.dart';
import 'package:nexa_files/ui/widgets/line_icon.dart';

void main() {
  const blue = Color(0xFF6CB4FF);

  test('todo ícone de traço é um caminho válido e cabe na grade de 24', () {
    for (final MapEntry(key: icon, value: d) in lineIconPaths.entries) {
      // Pontos do próprio traço: getBounds() inclui os pontos de controle das curvas, que ficam fora dele.
      final at = [
        for (final m in svgPath(d).computeMetrics())
          for (var i = 0; i <= 40; i++) m.getTangentForOffset(m.length * i / 40)!.position,
      ];
      final box = at.fold(Rect.fromPoints(at.first, at.first), (r, p) => r.expandToInclude(Rect.fromPoints(p, p)));
      expect(
        const Rect.fromLTRB(1, 1, 23, 23).expandToInclude(box),
        const Rect.fromLTRB(1, 1, 23, 23),
        reason: '$icon $box',
      );
    }
  });

  test('caminho SVG: relativos, arcos colados e fechamento', () {
    expect(svgPath('M4 6h16v12H4z').getBounds(), const Rect.fromLTRB(4, 6, 20, 18));
    expect(
      svgPath('M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18').getBounds(),
      rectMoreOrLessEquals(const Rect.fromLTRB(3, 3, 21, 21), epsilon: .1),
    );
    expect(() => svgPath('M0 0Q1 1 2 2'), throwsFormatException);
  });

  test('o azul do Nexa sai exato no escuro e mais fechado no claro', () {
    expect(appScheme(blue, Brightness.dark).primary, blue);
    expect(appScheme(blue, Brightness.light).primary, const Color(0xFF1A66B8));
    final oled = darkSurfaces(appScheme(blue, Brightness.dark), oled: true);
    expect([oled.surface, oled.surfaceContainerHigh], [Colors.black, const Color(0xFF151515)]);
  });

  testWidgets('textos usam Inter, sem o espaço extra do Material', (tester) async {
    late TextTheme text;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(appScheme(blue, Brightness.light)),
        home: Builder(
          builder: (context) {
            text = Theme.of(context).textTheme;
            return const SizedBox();
          },
        ),
      ),
    );
    for (final s in [text.bodyMedium!, text.titleMedium!, text.labelLarge!]) {
      expect([s.fontFamily, s.letterSpacing], ['Inter', 0]);
    }
  });

  test('quem vem da identidade antiga passa uma vez para o azul do Nexa', () {
    final old = Settings.fromJson(const {'dynamicColor': true, 'seedColor': 0xFF3D5AFE, 'oled': true});
    expect([old.dynamicColor, old.seedColor, old.oled], [false, defaultSeedColor, false]);
    // Depois da atualização, a escolha da pessoa fica.
    final chosen = Settings.fromJson(old.copyWith(dynamicColor: true, seedColor: 0xFF43A047).toJson());
    expect([chosen.dynamicColor, chosen.seedColor], [true, 0xFF43A047]);
  });

  test('Aparência: as escolhas ficam salvas e o padrão é o visual do Nexa', () {
    const d = Settings();
    expect(
      [d.themeMode, d.oled, d.iconShape, d.folderTint, d.fixedBar, d.viewMode],
      [
        ThemeMode.dark, false, IconShape.square, FolderTint.blue, false, ViewMode.list, //
      ],
    );
    const mine = Settings(
      themeMode: ThemeMode.light,
      oled: true,
      seedColor: 0xFF43A047,
      iconShape: IconShape.outline,
      folderTint: FolderTint.yellow,
      fixedBar: true,
      viewMode: ViewMode.compact,
      showHidden: true,
    );
    final back = Settings.fromJson(mine.toJson());
    expect(
      [back.iconShape, back.folderTint, back.fixedBar, back.oled],
      [
        IconShape.outline, FolderTint.yellow, true, true, //
      ],
    );
    final reset = AppearanceSection.reset(back);
    expect({...reset.toJson(), 'showHidden': false}, d.toJson(), reason: 'só a aparência volta ao padrão');
    expect(reset.showHidden, isTrue);
  });

  testWidgets('Aparência: tocar numa opção muda o tema na hora, inclusive em ícone const', (tester) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = AppState.instance;
    addTearDown(() => app.settings = const Settings());
    app.settings = const Settings();
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: app,
        builder: (context, _) => MaterialApp(
          locale: const Locale('pt'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: buildTheme(appScheme(blue, Brightness.dark), style: NexaStyle.of(app.settings)),
          home: Scaffold(body: SingleChildScrollView(child: AppearanceSection(app.settings))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final label in ['Círculo', 'Amarela', 'Fixa', 'Compacta', 'Preto OLED']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    final s = app.settings;
    expect(
      [s.iconShape, s.folderTint, s.fixedBar, s.viewMode, s.oled],
      [
        IconShape.circle, FolderTint.yellow, true, ViewMode.compact, true, //
      ],
    );
    final badge = tester.widget<Container>(
      find.descendant(of: find.byType(IconBadge).first, matching: find.byType(Container)),
    );
    expect((badge.decoration! as BoxDecoration).shape, BoxShape.circle);
  });

  testWidgets('ícone de traço não estica num espaço maior que ele', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: SizedBox.square(dimension: 104, child: LineIcon(Icons.delete_rounded, size: 48))),
      ),
    );
    final paint = find.descendant(of: find.byType(LineIcon), matching: find.byType(CustomPaint));
    expect(tester.getSize(paint), const Size.square(48));
  });

  test('cor do armazenamento: do app até 69%, amarelo de 70 a 89%, vermelho de 90 em diante', () {
    final scheme = appScheme(blue, Brightness.dark);
    const amber = Color(0xFFF5A524), red = Color(0xFFE5484D);
    expect([
      for (final f in [0.0, .5, .69, .694]) usageColor(f, scheme),
    ], everyElement(blue));
    expect([
      for (final f in [.696, .70, .84, .89, .894]) usageColor(f, scheme),
    ], everyElement(amber));
    expect([
      for (final f in [.896, .90, 1.0]) usageColor(f, scheme),
    ], everyElement(red));
    expect([almostFull(.89), almostFull(.90)], [false, true]);
  });
}
