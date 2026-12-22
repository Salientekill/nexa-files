import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/browser/browser_widgets.dart';
import 'package:nexa_files/ui/theme.dart';

void main() {
  // A fonte padrão dos testes é bem mais larga: a medida só vale com a do app.
  setUpAll(() async {
    final bytes = File('assets/fonts/Inter.ttf').readAsBytesSync();
    await (FontLoader('Inter')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  testWidgets('barra de colar com histórico cabe na tela do celular', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = AppState.instance;
    app.setClipboard(['/a/um.txt'], cut: false);
    app.setClipboard(['/a/dois.txt'], cut: true);
    addTearDown(app.clearClipboard);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(appScheme(const Color(0xFF2979FF), Brightness.dark)),
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const Scaffold(
          body: Column(children: [PasteBar(targetDir: '/b')]),
        ),
      ),
    );
    expect(app.clipHistory.length, greaterThan(1));
    expect(find.byTooltip('Cancelar'), findsOneWidget);
    expect(tester.getSize(find.byType(PasteBar)).height, lessThan(80));
  });
}
