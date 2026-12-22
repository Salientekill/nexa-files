import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/name_query.dart';
import 'package:nexa_files/l10n/app_localizations.dart';
import 'package:nexa_files/ui/analysis/items_page.dart';

void main() {
  final app = AppState.instance;
  setUp(() {
    app
      ..clearSearches()
      ..updateSettings(app.settings.copyWith(searchHistory: true));
  });

  test('nome: sem acento, sem maiúscula, palavras em qualquer ordem', () {
    bool has(String q, String name) => NameQuery(q).matches(name);
    expect(has('ferias', 'Praia - FÉRIAS.jpg'), isTrue);
    expect(has('férias', 'ferias.jpg'), isTrue);
    expect(has('ferias praia', 'Praia - Férias.jpg'), isTrue);
    expect(has('acao', 'Ac\u0327a\u0303o.pdf'), isTrue, reason: 'acento solto, como o Mac grava');
    expect(has('ferias neve', 'Praia - Férias.jpg'), isFalse);
    expect(has('.jpg', 'a.JPG'), isTrue);
    expect(has('  ', 'qualquer'), isTrue);
    expect(NameQuery('nota').rank(['minha nota', 'Nota 1', 'outra nota', 'nota 2'], (s) => s), [
      'Nota 1',
      'nota 2',
      'minha nota',
      'outra nota',
    ]);
  });

  test('histórico: mais nova primeiro, sem repetir, 12 no máximo, e nada com ele desligado', () {
    for (final q in ['ferias', ' ', 'contrato ', 'Férias']) {
      app.addSearch(q);
    }
    expect(app.recentSearches, ['Férias', 'contrato']);
    expect(app.exportJson(), isNot(contains('contrato')), reason: 'não vai no backup');
    app.removeSearch('contrato');
    expect(app.recentSearches, ['Férias']);
    for (var i = 0; i < 20; i++) {
      app.addSearch('b$i');
    }
    expect(app.recentSearches, hasLength(12));
    app
      ..clearSearches()
      ..updateSettings(app.settings.copyWith(searchHistory: false))
      ..addSearch('segredo');
    expect(app.recentSearches, isEmpty);
  });

  testWidgets('busca ao digitar, apagar volta às últimas, tocar numa repete', (tester) async {
    final dir = Directory.systemTemp.createTempSync('nexa_busca');
    addTearDown(() => dir.deleteSync(recursive: true));
    for (final n in ['Férias na praia.txt', 'contrato.txt', 'ferias.txt']) {
      File('${dir.path}/$n').writeAsStringSync('x');
    }
    app.addSearch('contrato');

    // A varredura roda em outro isolate: espera de verdade, até [done].
    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 100 && !done(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(done(), isTrue);
    }

    bool shows(String text) => find.text(text).evaluate().isNotEmpty;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: ItemsPage.search(dir.path),
      ),
    );
    await tester.pump();
    expect(find.text('Últimas buscas'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ferias');
    await until(() => shows('ferias.txt'));
    expect(shows('Férias na praia.txt'), isTrue);
    expect(shows('contrato.txt'), isFalse);
    expect(app.recentSearches, ['contrato'], reason: 'só digitar não entra no histórico');

    await tester.enterText(find.byType(TextField), 'ferias praia');
    await until(() => !shows('ferias.txt'));
    expect(shows('Férias na praia.txt'), isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(app.recentSearches, ['ferias praia', 'contrato']);

    await tester.tap(find.byTooltip('Limpar'));
    await tester.pump();
    expect(find.text('Últimas buscas'), findsOneWidget);
    expect(shows('Férias na praia.txt'), isFalse);

    await tester.tap(find.text('contrato'));
    await until(() => shows('contrato.txt'));

    await tester.enterText(find.byType(TextField), 'zzz');
    await until(() => shows('Buscar no conteúdo') || find.byType(FilledButton).evaluate().isNotEmpty);
    expect(find.byType(ListTile), findsNothing);
  });
}
