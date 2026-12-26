import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/platform_bridge.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/browser/browser_controller.dart';
import 'package:nexa_files/ui/browser/browser_keys.dart';
import 'package:nexa_files/ui/browser/browser_page.dart';
import 'package:nexa_files/ui/browser/browser_split.dart';
import 'package:nexa_files/ui/shell.dart';
import 'package:nexa_files/ui/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ctrl = BrowserController.instance, app = AppState.instance;
  late Directory dir;
  String at(String p) => [dir.path, ...p.split('/')].join(Platform.pathSeparator);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('nexa_split');
    for (final d in ['interno/docs/sub', 'interno/impostos', 'cartao']) {
      Directory(at(d)).createSync(recursive: true);
    }
    for (final f in ['a.txt', 'b.txt', 'c.txt']) {
      File(at('interno/docs/$f')).writeAsStringSync(f);
    }
    app.volumes = [
      StorageVolume(path: at('interno'), label: 'Interno', total: 1, free: 1),
      StorageVolume(path: at('cartao'), label: 'Cartão', total: 1, free: 1, removable: true),
    ];
  });
  tearDown(() async {
    ctrl.closeSide();
    while (ctrl.tabs.isNotEmpty) {
      ctrl.closeTab(0);
    }
    // O Windows não apaga pasta que ainda está sendo observada.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // fica para o sistema limpar
    }
  });

  /// Duas janelas, com docs em uso à esquerda e impostos à direita.
  Future<(BrowserTab, BrowserTab)> two() async {
    await ctrl.open(at('interno/docs'), newTab: true);
    await ctrl.open(at('interno/impostos'), newTab: true);
    ctrl.switchTab(0);
    await ctrl.openSide();
    return (ctrl.tabs[0], ctrl.tabs[1]);
  }

  test('abrir ao lado usa a vizinha; o foco troca quem age sem trocar os lados', () async {
    final (docs, taxes) = await two();
    expect(ctrl.sides, (docs, taxes));
    ctrl.focus(taxes);
    expect(ctrl.tab, taxes);
    expect(ctrl.sides, (docs, taxes), reason: 'só muda quem está em uso');
    await ctrl.open(at('interno'));
    expect([docs.path, taxes.path], [at('interno/docs'), at('interno')]);
    ctrl.swapSides();
    expect(ctrl.sides, (taxes, docs));
    expect(ctrl.tab, taxes);
    ctrl.closeSide();
    expect(ctrl.sides, isNull);
    expect(ctrl.tab, taxes, reason: 'fica a que estava em uso');
  });

  test('com uma janela só, abre outra no armazenamento dela', () async {
    await ctrl.open(at('interno/docs'), newTab: true);
    await ctrl.openSide();
    expect(ctrl.tabs, hasLength(2));
    expect(ctrl.side!.path, at('interno'));
    expect(ctrl.tab.path, at('interno/docs'));
  });

  test('escolher na faixa a janela do outro lado passa para lá; outra entra no lado em uso', () async {
    final (docs, taxes) = await two();
    await ctrl.open(at('cartao'), newTab: true);
    final card = ctrl.tab;
    expect(ctrl.sides, (card, taxes));
    ctrl.switchTab(1);
    expect((ctrl.tab, ctrl.sides), (taxes, (card, taxes)));
    ctrl.switchTab(0);
    expect(ctrl.sides, (card, docs));
  });

  test('fechar janelas nunca deixa um lado vazio nem os dois iguais', () async {
    final (docs, taxes) = await two();
    await ctrl.open(at('cartao'), newTab: true);
    final card = ctrl.tab;
    ctrl.closeTab(ctrl.tabs.indexOf(taxes)); // a do outro lado
    expect(ctrl.side, docs);
    expect(ctrl.tab, card);
    ctrl.closeTab(ctrl.tabs.indexOf(card)); // a em uso: sobra uma só
    expect((ctrl.tab, ctrl.side), (docs, null));
    await ctrl.openSide();
    ctrl.closeOthers();
    expect(ctrl.side, isNull);
  });

  test('recarregar e renomear valem para os dois lados', () async {
    final (docs, taxes) = await two();
    File(at('interno/impostos/novo.txt')).writeAsStringSync('x');
    File(at('interno/docs/d.txt')).writeAsStringSync('x');
    await ctrl.refresh();
    expect(taxes.entries.map((e) => e.name), ['novo.txt']);
    expect(docs.entries, hasLength(5));
    Directory(at('interno/impostos')).renameSync(at('interno/taxas'));
    app.pathsMoved({at('interno/impostos'): at('interno/taxas')});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(taxes.path, at('interno/taxas'));
    expect(taxes.entries, hasLength(1));
  });

  test('lembra as duas pastas e os lados', () async {
    final (_, taxes) = await two();
    ctrl.focus(taxes);
    expect((app.activeTab, app.sideTab, app.sideLeft), (1, 0, true));
    ctrl.closeSide();
    expect(app.sideTab, -1);
  });

  test('arrastar: move no mesmo armazenamento, copia para outro, e recusa o que não dá', () {
    final a = [at('interno/docs/a.txt')];
    expect(dragMoves(a, at('interno/impostos')), isTrue);
    expect(dragMoves(a, at('cartao')), isFalse);
    expect(cannotGoTo(a, at('interno/impostos')), isNull);
    expect(cannotGoTo(a, at('interno/docs')), isNotNull);
    expect(cannotGoTo([at('interno/docs')], at('interno/docs/sub')), isNotNull);
    expect(browserKeyFor(LogicalKeyboardKey.f6), BrowserKey.otherPane);
  });

  Future<void> show(WidgetTester t, Size size, {double scale = 1}) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await two();
      Nav.instance.value = Nav.files;
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('pt'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: buildTheme(appScheme(const Color(defaultSeedColor), Brightness.dark)),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const Shell(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester t, [bool Function()? done]) async {
    for (var i = 0; i < (done == null ? 6 : 50) && !(done?.call() ?? false); i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('tela larga mostra os dois; estreita, só o que está em uso', (t) async {
    await show(t, const Size(1200, 800));
    expect(find.byType(BrowserPane), findsNWidgets(2));
    expect(find.byType(FloatingActionButton), findsOneWidget, reason: 'só no lado em uso');
    t.view.physicalSize = const Size(400, 800);
    await t.pump();
    expect(find.byType(BrowserPane), findsOneWidget);
    expect(find.text('a.txt'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('tocar num lado passa a usá-lo; os botões mandam para o outro', (t) async {
    await show(t, const Size(1200, 800));
    await t.longPress(find.text('a.txt'));
    await t.pump(const Duration(milliseconds: 300));
    expect(ctrl.tab.selected, {at('interno/docs/a.txt')});
    await t.tap(find.text('Mover para o outro lado'));
    await settle(t, () => ctrl.side!.entries.isNotEmpty && ctrl.tab.entries.length == 3);
    await t.pump();
    expect(File(at('interno/impostos/a.txt')).existsSync(), isTrue);
    expect(File(at('interno/docs/a.txt')).existsSync(), isFalse);
    expect(ctrl.tab.selected, isEmpty);
    expect(find.text('a.txt'), findsOneWidget, reason: 'agora aparece do outro lado');
    await t.tapAt(t.getCenter(find.byType(BrowserPane).last));
    expect(ctrl.tab.path, at('interno/impostos'));
    await settle(t);
    await t.pump(const Duration(seconds: 12)); // o cartão com "Desfazer" sai
  });

  testWidgets('arrastar o que está marcado move para o outro lado, com aviso antes de soltar', (t) async {
    await show(t, const Size(1200, 800));
    ctrl
      ..toggleSelect(at('interno/docs/a.txt'))
      ..toggleSelect(at('interno/docs/b.txt'));
    await t.pump();
    final panes = [for (final e in find.byType(BrowserPane).evaluate()) t.getRect(find.byWidget(e.widget))];
    final g = await t.startGesture(t.getCenter(find.text('a.txt')), kind: PointerDeviceKind.mouse);
    for (var k = 1; k <= 8; k++) {
      await g.moveTo(Offset.lerp(t.getCenter(find.text('a.txt').first), panes.last.center, k / 8)!);
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(find.text('2 itens'), findsWidgets);
    expect(find.text('Solte para mover para impostos'), findsOneWidget);
    expect(find.text('Copiar para o outro lado'), findsNothing, reason: 'a barra cobriria o aviso');
    await g.up();
    await settle(t, () => ctrl.side!.entries.length == 2);
    expect(Directory(at('interno/impostos')).listSync(), hasLength(2));
    expect(File(at('interno/docs/a.txt')).existsSync(), isFalse);
    await t.pump(const Duration(seconds: 12)); // o cartão com "Desfazer" sai
  });

  testWidgets('letra grande e largura mínima não estouram', (t) async {
    await show(t, const Size(700, 400), scale: 1.6);
    expect(find.byType(BrowserPane), findsNWidgets(2));
    ctrl.selectAll();
    await t.pump();
    expect(t.takeException(), isNull);
    await settle(t);
  });
}
