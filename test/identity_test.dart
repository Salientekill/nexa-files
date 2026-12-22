import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/ui/theme.dart';
import 'package:nexa_files/ui/widgets/line_icon.dart';

void main() {
  const blue = Color(0xFF6CB4FF);

  test('todo ícone de traço é um caminho válido e cabe na grade de 24', () {
    for (final MapEntry(key: icon, value: d) in lineIconPaths.entries) {
      final box = svgPath(d).getBounds();
      expect(box.isEmpty, isFalse, reason: '$icon');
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
    final old = Settings.fromJson(const {'dynamicColor': true, 'seedColor': 0xFF3D5AFE, 'oled': false});
    expect([old.dynamicColor, old.seedColor, old.oled], [false, defaultSeedColor, false]);
    // Depois da atualização, a escolha da pessoa fica.
    final chosen = Settings.fromJson(old.copyWith(dynamicColor: true, seedColor: 0xFF43A047).toJson());
    expect([chosen.dynamicColor, chosen.seedColor], [true, 0xFF43A047]);
  });
}
