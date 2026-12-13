import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/ui/browser/browser_controller.dart';
import 'package:nexa_files/ui/shell.dart';
import 'package:nexa_files/ui/widgets/swipe_switcher.dart';

void main() {
  testWidgets('arrastar chama a direção certa; arraste curto e lista horizontal não trocam', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SwipeSwitcher(
          onSwipe: (d) {
            calls.add(d);
            return () => calls.add(0);
          },
          child: Column(
            children: [
              SizedBox(
                height: 100,
                child: ListView(
                  key: const Key('faixa'),
                  scrollDirection: Axis.horizontal,
                  children: const [SizedBox(width: 3000)],
                ),
              ),
              const Expanded(
                child: ColoredBox(key: Key('corpo'), color: Colors.black, child: SizedBox.expand()),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.fling(find.byKey(const Key('corpo')), const Offset(-200, 0), 1000);
    await tester.pumpAndSettle();
    await tester.fling(find.byKey(const Key('corpo')), const Offset(200, 0), 1000);
    await tester.pumpAndSettle();
    expect(calls, [1, -1]);
    calls.clear();
    await tester.timedDrag(find.byKey(const Key('corpo')), const Offset(-80, 0), const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(calls, [1, 0]); // desistiu: foi e desfez
    calls.clear();
    await tester.fling(find.byKey(const Key('faixa')), const Offset(-200, 0), 1000);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
  });

  test('a fila passa por todas as janelas antes da próxima aba', () {
    final browser = BrowserController.instance;
    browser.tabs.addAll([BrowserTab(Directory.systemTemp.path), BrowserTab(Directory.systemTemp.path)]);
    final nav = Nav.instance..value = Nav.home;
    final seen = <(int, int)>[];
    while (nav.step(1) != null) {
      seen.add((nav.value, browser.index));
    }
    expect(seen, [(Nav.files, 0), (Nav.files, 1), (Nav.analysis, 1), (Nav.network, 1)]);
    nav.step(-1);
    nav.step(-1);
    expect((nav.value, browser.index), (Nav.files, 1));
    nav.value = Nav.home;
    expect(nav.step(-1), isNull);
    final undo = nav.step(1)!;
    expect((nav.value, browser.index), (Nav.files, 0));
    undo();
    expect((nav.value, browser.index), (Nav.home, 1));
  });
}
