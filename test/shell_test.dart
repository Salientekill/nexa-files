import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/platform_bridge.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/browser/browser_controller.dart';
import 'package:nexa_files/ui/floating_nav_bar.dart';
import 'package:nexa_files/ui/shell.dart';
import 'package:nexa_files/ui/theme.dart';

void main() {
  const labels = ['Início', 'Arquivos', 'Análise', 'Rede'];
  final items = [for (final l in labels) (Icons.home_rounded, l)];

  Future<List<int>> pumpBar(WidgetTester tester, {double width = 360, double text = 1}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(text)),
          child: Scaffold(
            bottomNavigationBar: FloatingNavBar(index: 0, items: items, onTap: taps.add),
          ),
        ),
      ),
    );
    return taps;
  }

  testWidgets('barra: o toque pega em qualquer ponto da largura, sem vão entre as abas', (tester) async {
    final taps = await pumpBar(tester);
    final bar = tester.getRect(find.byType(Row).first);
    for (var x = bar.left + 1; x < bar.right; x += 4) {
      await tester.tapAt(Offset(x, bar.center.dy));
    }
    expect(taps.length, ((bar.width - 1) / 4).ceil());
    expect(taps.toSet(), {0, 1, 2, 3});
  });

  testWidgets('barra: só a aba aberta mostra o nome e nada estoura com letra grande em tela estreita', (tester) async {
    await pumpBar(tester, width: 320, text: 3);
    expect(tester.takeException(), isNull);
    expect(find.text('Início'), findsOneWidget);
    expect(find.text('Rede'), findsNothing);
    expect(find.bySemanticsLabel('Rede'), findsOneWidget);
  });

  testWidgets('"+" e fim da lista ficam acima da barra; com arquivos marcados ela dá lugar às ações', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('nexa_shell');
    addTearDown(() => dir.deleteSync(recursive: true));
    for (var i = 0; i < 30; i++) {
      File('${dir.path}/arquivo_$i.txt').writeAsStringSync('x');
    }
    AppState.instance.volumes = [StorageVolume(path: dir.path, label: 'Interno', total: 100, free: 15)];
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: buildTheme(appScheme(const Color(defaultSeedColor), Brightness.light)),
          home: const Shell(),
        ),
      );
      Nav.instance.openPlace(dir.path);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final bar = find.byType(FloatingNavBar);
    final top = tester.getRect(find.descendant(of: bar, matching: find.byType(Material)).first).top;
    expect(tester.getRect(find.byType(FloatingActionButton)).bottom, lessThanOrEqualTo(top));

    final tab = BrowserController.instance.tab;
    expect(tab.visible, hasLength(30));
    await tester.drag(find.text('arquivo_0.txt'), const Offset(0, -5000));
    await tester.pump(const Duration(seconds: 1));
    final last = find.text(tab.visible.last.path.split(Platform.pathSeparator).last);
    expect(tester.getRect(last).bottom, lessThan(tester.getRect(find.byType(FloatingActionButton)).top));

    BrowserController.instance.toggleSelect(tab.visible.last.path);
    await tester.pump();
    expect(bar, findsNothing);
    BrowserController.instance.clearSelection();
    await tester.pump();
    expect(bar, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
