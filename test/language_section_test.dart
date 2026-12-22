import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/settings_sections.dart';

void main() {
  testWidgets('idioma: o título cabe numa linha e o menu mostra as opções', (t) async {
    // A fonte dos testes é quadrada, bem mais larga que a real: 480 aqui equivale a um celular estreito.
    t.view.physicalSize = const Size(480, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: LanguageSection(const Settings())),
      ),
    );
    await t.pumpAndSettle();
    expect(t.getSize(find.text('Language')).height, lessThan(30));
    await t.tap(find.text('Automatic'));
    await t.pumpAndSettle();
    expect(find.text('Português (Brasil)'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
  });
}
