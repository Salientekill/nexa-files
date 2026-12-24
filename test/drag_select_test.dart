import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/l10n/app_localizations.dart';
import 'package:nexa_files/ui/analysis/items_page.dart';
import 'package:nexa_files/ui/widgets/drag_select.dart';

/// Lista (ou grade de 3) de [count] itens de 50 px, numa tela de 300 × 400.
class _Demo extends StatefulWidget {
  const _Demo({this.count = 100, this.grid = false, this.initial = const {}});
  final int count;
  final bool grid;
  final Set<int> initial;

  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> {
  late Set<int> selected = {...widget.initial};
  late int count = widget.count;
  final scroll = ScrollController();
  final drags = <bool>[];

  void shrink(int to) => setState(() => count = to);

  @override
  Widget build(BuildContext context) {
    Widget item(BuildContext _, int i) => DragSelectItem(
      index: i,
      builder: (_, hold) => InkWell(onTap: () {}, onLongPress: hold, child: Text('i$i')),
    );
    return DragSelect<int>(
      selected: selected,
      keyAt: (i) => i < count ? i : null,
      skip: (i) => i == 3,
      onChanged: (s) => setState(() => selected = s),
      onDragging: drags.add,
      child: widget.grid
          ? GridView.builder(
              controller: scroll,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisExtent: 50),
              itemCount: count,
              itemBuilder: item,
            )
          : ListView.builder(controller: scroll, itemExtent: 50, itemCount: count, itemBuilder: item),
    );
  }
}

void main() {
  Future<_DemoState> open(WidgetTester tester, _Demo demo) async {
    tester.view
      ..physicalSize = const Size(300, 400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Material(child: demo)));
    return tester.state(find.byType(_Demo));
  }

  Future<TestGesture> hold(WidgetTester tester, Offset at) async {
    final g = await tester.startGesture(at);
    await tester.pump(const Duration(milliseconds: 600));
    return g;
  }

  testWidgets('segurar e deslizar marca o caminho; voltar desmarca', (tester) async {
    final s = await open(tester, const _Demo());
    final g = await hold(tester, const Offset(150, 125)); // item 2
    expect(s.selected, {2});
    await g.moveTo(const Offset(150, 275)); // item 5, passando pelo 3, que o arrasto pula
    await tester.pump();
    expect(s.selected, {2, 4, 5});
    await g.moveTo(const Offset(150, 225));
    await tester.pump();
    expect(s.selected, {2, 4});
    await g.moveTo(const Offset(150, 85)); // acima do ponto de partida
    await tester.pump();
    expect(s.selected, {1, 2});
    await g.up();
    expect(s.drags, [true, false]);
    expect(s.scroll.offset, 0, reason: 'arrastar para marcar não rola a lista');
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -100));
    await tester.pump();
    expect(s.scroll.offset, greaterThan(0), reason: 'sem segurar, o dedo continua rolando');
    expect(s.selected, {1, 2});
  });

  testWidgets('começar num item marcado desmarca no caminho', (tester) async {
    final s = await open(tester, const _Demo(initial: {4, 5, 6, 9}));
    final g = await hold(tester, const Offset(150, 225));
    await g.moveTo(const Offset(150, 275));
    await tester.pump();
    expect(s.selected, {6, 9});
    await g.up();
  });

  testWidgets('dedo parado e com tremida marca só um', (tester) async {
    final s = await open(tester, const _Demo());
    final g = await hold(tester, const Offset(150, 148)); // quase no item 3
    await g.moveBy(const Offset(2, 8));
    await tester.pump(const Duration(seconds: 1));
    await g.up();
    expect(s.selected, {2});
  });

  testWidgets('na borda a lista rola sozinha, marca até o fim e para ao soltar', (tester) async {
    final s = await open(tester, const _Demo(count: 40));
    final g = await hold(tester, const Offset(150, 225)); // item 4
    await g.moveTo(const Offset(150, 396));
    for (var i = 0; i < 240; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(s.scroll.offset, s.scroll.position.maxScrollExtent);
    expect(s.selected, {for (var i = 4; i < 40; i++) i});
    await g.moveTo(const Offset(150, 4));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 160));
    await g.up();
    final at = s.scroll.offset;
    expect(at, inExclusiveRange(0, s.scroll.position.maxScrollExtent));
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.scroll.offset, at);
  });

  testWidgets('grade segue a ordem de leitura, e o vazio depois do último vale como ele', (tester) async {
    final s = await open(tester, const _Demo(count: 11, grid: true));
    final g = await hold(tester, const Offset(150, 75)); // linha 1, meio: item 4
    await g.moveTo(const Offset(50, 125)); // linha 2, primeira coluna: item 6
    await tester.pump();
    expect(s.selected, {4, 5, 6});
    await g.moveTo(const Offset(290, 280)); // abaixo do último (10)
    await tester.pump();
    expect(s.selected, {for (var i = 4; i < 11; i++) i});
    await g.up();
  });

  testWidgets('a lista mudou no meio do arrasto: para sem marcar o que não devia', (tester) async {
    final s = await open(tester, const _Demo(count: 8));
    final g = await hold(tester, const Offset(150, 325)); // item 6
    s.shrink(5);
    await tester.pump();
    await g.moveTo(const Offset(150, 25));
    await tester.pump();
    expect(s.selected, {6});
    expect(s.drags, [true, false]);
    await g.up();
  });

  testWidgets('duplicados: arrastar por cima não marca a cópia que fica', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final items = [
      for (final (g, n) in const [(1, 'a'), (1, 'b'), (2, 'c'), (2, 'd')])
        AnalysisItem(path: '/x/$n.txt', size: 10, group: g, modified: DateTime(2026, 1, n.codeUnitAt(0) - 96)),
    ];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ItemsPage.list('/x', 'Duplicados', '', items, mode: ItemsMode.duplicates),
      ),
    );
    await tester.pump();
    final g = await hold(tester, tester.getCenter(find.text('b.txt')));
    await g.moveTo(tester.getCenter(find.text('d.txt')));
    await tester.pump();
    await g.up();
    await tester.pump();
    final on = tester.widgetList<ListTile>(find.byType(ListTile)).where((t) => t.selected);
    String? name(ListTile t) =>
        tester.widget<Text>(find.descendant(of: find.byWidget(t.title!), matching: find.byType(Text))).data;
    expect([for (final t in on) name(t)], ['b.txt', 'd.txt']);
  });
}
