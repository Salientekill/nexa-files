import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/platform_bridge.dart';
import 'package:nexa_files/core/transfer.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/browser/browser_controller.dart';
import 'package:nexa_files/ui/floating_nav_bar.dart';
import 'package:nexa_files/ui/shell.dart';
import 'package:nexa_files/ui/tasks_panel.dart';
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

    await tester.pumpAndSettle(); // o efeito elástico do fim da rolagem termina antes de medir
    final before = tester.getTopLeft(last);
    BrowserController.instance.toggleSelect(tab.visible.last.path);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(bar, findsNothing);
    expect(tester.getTopLeft(last), before, reason: 'marcar um arquivo não mexe na lista, nem no fim dela');
    final actions = tester.getRect(find.byType(FloatingBar));
    expect(tester.getRect(last).bottom, lessThan(actions.top), reason: 'as ações não cobrem o último arquivo');
    // Uma cópia em andamento: o cartão fica acima das ações, senão não daria para pôr outra na fila.
    final task = TransferTask(sources: ['${dir.path}/arquivo_0.txt'], targetDir: '/nada', move: false);
    AppState.instance.tasks.add(task);
    void redraw() => tester.element(find.byType(TasksPanel)).markNeedsBuild(); // sem recarregar a pasta
    redraw();
    await tester.pump();
    final card = find.descendant(of: find.byType(TasksPanel), matching: find.byType(Material)).first;
    expect(tester.getRect(card).bottom, lessThanOrEqualTo(tester.getRect(find.text('Copiar')).top));
    AppState.instance.tasks.remove(task);
    redraw();
    await tester.pump();
    for (final l in ['Copiar', 'Mover', 'Excluir', 'Renomear', 'Mais']) {
      expect(find.text(l), findsOneWidget);
    }
    expect(find.text('1 selecionado'), findsOneWidget);
    BrowserController.instance.clearSelection();
    await tester.pump();
    expect(bar, findsOneWidget);
    expect(find.text('30 itens · Nome ↑'), findsOneWidget);

    // Fixar vários pela seleção: vão juntos para o começo; repetir com todos fixados solta.
    final ctrl = BrowserController.instance;
    final picked = [tab.visible[20].path, tab.visible[25].path];
    Future<void> more(String label) async {
      picked.forEach(ctrl.toggleSelect);
      await tester.pump();
      await tester.tap(find.text('Mais'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pumpAndSettle();
    }

    await more('Fixar no topo');
    expect([for (final e in tab.visible.take(2)) e.path], picked);
    expect(tab.selected, isEmpty);
    await more('Desafixar do topo');
    expect([tab.visible[20].path, tab.visible[25].path], picked);
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    // Voltar com o menu aberto só fecha o menu, em qualquer aba; de Análise e Rede volta ao Início.
    bool? handles; // o que o app disse ao Android: true = "deixa o voltar comigo"
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') handles = call.arguments as bool;
      return null;
    });
    // O Flutter só fala com o Android com o app na frente.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    for (final at in [Nav.home, Nav.files, Nav.network]) {
      Nav.instance.value = at;
      await tester.pump(const Duration(seconds: 1));
      Shell.scaffoldKey.currentState!.openDrawer();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(handles, isTrue, reason: 'com o menu aberto, na aba $at');
      await back();
      expect((Shell.scaffoldKey.currentState!.isDrawerOpen, Nav.instance.value), (false, at));
    }
    await back();
    expect(Nav.instance.value, Nav.home);
    await tester.pump(const Duration(seconds: 1));
    expect(handles, isFalse, reason: 'no Início, voltar sai do app');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('letra em 200% numa tela estreita: nenhuma aba estoura', (tester) async {
    tester.view.physicalSize = const Size(340, 760);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final dir = Directory.systemTemp.createTempSync('nexa_large');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/um arquivo de nome bem comprido.txt').writeAsStringSync('x');
    AppState.instance.volumes = [StorageVolume(path: dir.path, label: 'Armazenamento interno', total: 100, free: 15)];
    Nav.instance.value = Nav.home;
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: buildTheme(appScheme(const Color(defaultSeedColor), Brightness.dark)),
          home: const Shell(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    for (final at in [Nav.home, Nav.files, Nav.analysis, Nav.network]) {
      Nav.instance.value = at;
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'aba $at');
    }
    Shell.scaffoldKey.currentState!.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull, reason: 'menu lateral');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
