import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
}
