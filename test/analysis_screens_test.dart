import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/l10n/app_localizations.dart';
import 'package:nexa_files/ui/analysis/items_page.dart';
import 'package:nexa_files/ui/widgets/line_icon.dart';
import 'package:nexa_files/ui/analysis/list_tools.dart';
import 'package:nexa_files/ui/widgets/common.dart';
import 'package:nexa_files/ui/widgets/run_each.dart';
import 'package:nexa_files/ui/widgets/work_cards.dart';

Widget _app(Widget home) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

Finder findLineIcon(IconData icon) => find.byWidgetPredicate((w) => w is LineIcon && w.icon == icon);

void main() {
  testWidgets('ordenar uma lista pronta e selecionar tudo', (tester) async {
    await tester.pumpWidget(
      _app(
        ItemsPage.list('/x', 'Lista', '', const [
          AnalysisItem(path: '/x/b.txt', size: 5),
          AnalysisItem(path: '/x/a.txt', size: 1),
          AnalysisItem(path: '/x/c.txt', size: 9),
        ]),
      ),
    );
    await tester.pumpAndSettle();
    List<String> shown() {
      final names = ['a.txt', 'b.txt', 'c.txt'];
      return names..sort((a, b) => tester.getTopLeft(find.text(a)).dy.compareTo(tester.getTopLeft(find.text(b)).dy));
    }

    expect(shown(), ['b.txt', 'a.txt', 'c.txt']);
    await tester.tap(findLineIcon(Icons.sort_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckedPopupMenuItem<ItemSort>).first); // maiores primeiro
    await tester.pumpAndSettle();
    expect(shown(), ['c.txt', 'b.txt', 'a.txt']);
    await tester.tap(findLineIcon(Icons.select_all_rounded));
    await tester.pump();
    expect(tester.widgetList<Checkbox>(find.byType(Checkbox)).every((c) => c.value!), isTrue);
  });

  testWidgets('avisos cabem com a tela deitada e a letra grande', (tester) async {
    tester.view
      ..physicalSize = const Size(640, 320)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2), disableAnimations: true),
          child: Scaffold(
            body: EmptyState(
              icon: Icons.error,
              title: 'Não foi possível analisar',
              message: 'Uma mensagem comprida de erro ' * 4,
              action: FilledButton(onPressed: () {}, child: const Text('Tentar de novo')),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('excluir muitos mostra o andamento e Cancelar para no meio', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      _app(
        WorkCards(
          child: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    final run = runEach(context, 'Excluindo', List.generate(100, (i) => i), (i, _) async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return i != 1;
    });
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Excluindo'), findsOneWidget);
    await tester.tap(findLineIcon(Icons.close_rounded));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    final r = await run;
    expect(find.text('Excluindo'), findsNothing);
    expect((r.skipped, r.failed), (1, 0));
    expect(r.done.length, inInclusiveRange(5, 40));
  });

  testWidgets('selecionar tudo para no limite e avisa', (tester) async {
    final items = [for (var i = 0; i < selectAllMax + 5; i++) AnalysisItem(path: '/x/$i.txt', size: 1)];
    await tester.pumpWidget(_app(ItemsPage.list('/x', 'Lista', '', items)));
    await tester.pumpAndSettle();
    await tester.tap(findLineIcon(Icons.select_all_rounded));
    await tester.pump();
    expect(find.textContaining('20'), findsWidgets);
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
