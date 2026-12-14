import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/l10n/app_localizations.dart';
import 'package:nexa_files/ui/analysis/items_page.dart';

void main() {
  testWidgets('voltar com itens marcados só desmarca; o resultado da análise fica na tela', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ItemsPage.list('/x', 'Resultado', '', const [AnalysisItem(path: '/x/a.txt', size: 10)]),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('a.txt'));
    await tester.pump();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('a.txt'), findsOneWidget, reason: 'não pode sair da tela');
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('a.txt'), findsNothing, reason: 'sem seleção, volta normalmente');
  });
}
