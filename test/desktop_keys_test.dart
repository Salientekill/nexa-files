import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind, kBackMouseButton, kForwardMouseButton;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/launch_args.dart';
import 'package:nexa_files/l10n/app_localizations.dart';
import 'package:nexa_files/ui/browser/browser_controller.dart';
import 'package:nexa_files/ui/browser/browser_keys.dart';
import 'package:nexa_files/ui/browser/browser_page.dart';
import 'package:nexa_files/ui/shell.dart';

void main() {
  group('browserKeyFor', () {
    test('teclas do Explorador', () {
      expect(browserKeyFor(LogicalKeyboardKey.backspace), BrowserKey.back);
      expect(browserKeyFor(LogicalKeyboardKey.arrowLeft, alt: true), BrowserKey.back);
      expect(browserKeyFor(LogicalKeyboardKey.arrowRight, alt: true), BrowserKey.forward);
      expect(browserKeyFor(LogicalKeyboardKey.arrowUp, alt: true), BrowserKey.up);
      expect(browserKeyFor(LogicalKeyboardKey.delete), BrowserKey.delete);
      expect(browserKeyFor(LogicalKeyboardKey.delete, shift: true), BrowserKey.deletePermanently);
      expect(browserKeyFor(LogicalKeyboardKey.f2), BrowserKey.rename);
      expect(browserKeyFor(LogicalKeyboardKey.f5), BrowserKey.refresh);
      expect(browserKeyFor(LogicalKeyboardKey.enter), BrowserKey.open);
      expect(browserKeyFor(LogicalKeyboardKey.keyA, ctrl: true), BrowserKey.selectAll);
      expect(browserKeyFor(LogicalKeyboardKey.keyC, ctrl: true), BrowserKey.copy);
      expect(browserKeyFor(LogicalKeyboardKey.keyX, ctrl: true), BrowserKey.cut);
      expect(browserKeyFor(LogicalKeyboardKey.keyV, ctrl: true), BrowserKey.paste);
      expect(browserKeyFor(LogicalKeyboardKey.keyN, ctrl: true, shift: true), BrowserKey.newFolder);
      expect(browserKeyFor(LogicalKeyboardKey.tab, ctrl: true), BrowserKey.nextTab);
      expect(browserKeyFor(LogicalKeyboardKey.tab, ctrl: true, shift: true), BrowserKey.previousTab);
    });

    test('letras soltas e combinações desconhecidas não são atalhos', () {
      expect(browserKeyFor(LogicalKeyboardKey.keyA), isNull, reason: 'digitar "a" não seleciona tudo');
      expect(browserKeyFor(LogicalKeyboardKey.keyC, ctrl: true, shift: true), isNull);
      expect(browserKeyFor(LogicalKeyboardKey.backspace, shift: true), isNull);
      expect(browserKeyFor(LogicalKeyboardKey.arrowLeft), isNull);
      expect(browserKeyFor(LogicalKeyboardKey.arrowLeft, alt: true, ctrl: true), isNull);
    });
  });

  group('folderFromArgs', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('nexa_args_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('pasta abre ela; arquivo abre a pasta dele; opções e caminhos inexistentes são ignorados', () {
      final dir = tmp.resolveSymbolicLinksSync();
      final f = File(joinPath(dir, 'a.txt'))..writeAsStringSync('x');
      expect(folderFromArgs([]), isNull);
      expect(folderFromArgs(['--verbose', joinPath(dir, 'nao-existe')]), isNull);
      expect(folderFromArgs(['--verbose', dir]), dir);
      expect(folderFromArgs([f.path]), dir);
    });
  });

  group('navegador pelo teclado e mouse', () {
    late Directory tmp;
    late String dir;
    final ctrl = BrowserController.instance;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('nexa_keys_');
      dir = tmp.resolveSymbolicLinksSync();
      for (final n in ['a.txt', 'b.txt', 'c.txt', 'd.txt']) {
        File(joinPath(dir, n)).writeAsStringSync(n);
      }
      Directory(joinPath(dir, 'sub')).createSync();
      AppState.instance.volumes = [];
      AppState.instance.clipboard = null;
    });
    tearDown(() {
      while (ctrl.tabs.isNotEmpty) {
        ctrl.closeTab(0);
      }
      tmp.deleteSync(recursive: true);
    });

    Future<void> pumpBrowser(WidgetTester t) async {
      await t.runAsync(() => ctrl.open(dir, newTab: true));
      Nav.instance.value = Nav.files;
      await t.pumpWidget(
        const MaterialApp(
          locale: Locale('pt'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BrowserPage(),
        ),
      );
      await t.pump();
    }

    Future<void> settle(WidgetTester t) async {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
    }

    // Sem pumpAndSettle: com a barra fina de carregamento (indeterminada) a tela pode não assentar nunca.
    Future<void> openDialog(WidgetTester t) async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }

    Set<String> selectedNames() => {for (final p in ctrl.tab.selected) baseName(p)};

    testWidgets('Ctrl+A, Esc, Ctrl+clique e Shift+clique', (t) async {
      await pumpBrowser(t);
      expect(find.text('a.txt'), findsOneWidget);

      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyA);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pump();
      expect(selectedNames(), {'a.txt', 'b.txt', 'c.txt', 'd.txt', 'sub'});

      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pump();
      expect(ctrl.tab.selected, isEmpty);

      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.tap(find.text('b.txt'));
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pump();
      expect(selectedNames(), {'b.txt'}, reason: 'Ctrl+clique marca, não abre');

      await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.tap(find.text('d.txt'));
      await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.pump();
      expect(selectedNames(), {'b.txt', 'c.txt', 'd.txt'}, reason: 'intervalo do último clicado até aqui');
    });

    testWidgets('Ctrl+C guarda na área de transferência; Delete e F2 abrem os diálogos', (t) async {
      await pumpBrowser(t);
      ctrl.toggleSelect(joinPath(dir, 'a.txt'));
      await t.pump();
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyC);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pump();
      expect(AppState.instance.clipboard?.paths, [joinPath(dir, 'a.txt')]);
      expect(AppState.instance.clipboard?.cut, isFalse);
      expect(ctrl.tab.selected, isEmpty);

      ctrl.toggleSelect(joinPath(dir, 'b.txt'));
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.f2);
      await openDialog(t);
      expect(find.byType(TextField), findsOneWidget, reason: 'diálogo de renomear');
      expect(find.text('b.txt'), findsWidgets);

      // Com o diálogo aberto, Backspace e Ctrl+A são do campo de texto, não do navegador.
      await t.sendKeyEvent(LogicalKeyboardKey.backspace);
      await t.pump();
      expect(ctrl.tab.path, dir);
      await t.tap(find.descendant(of: find.byType(Dialog), matching: find.text('Cancelar')));
      await openDialog(t);

      ctrl.toggleSelect(joinPath(dir, 'c.txt'));
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.delete);
      await openDialog(t);
      expect(find.byType(AlertDialog), findsOneWidget, reason: 'Delete pede confirmação como o botão');
      await t.tap(find.descendant(of: find.byType(Dialog), matching: find.text('Cancelar')));
      await openDialog(t);
      expect(File(joinPath(dir, 'c.txt')).existsSync(), isTrue);
    });

    testWidgets('Backspace e botão voltar do mouse voltam; avançar do mouse avança', (t) async {
      await pumpBrowser(t);
      await t.runAsync(() => ctrl.open(joinPath(dir, 'sub')));
      await t.pump();
      expect(ctrl.tab.path, joinPath(dir, 'sub'));

      await t.sendKeyEvent(LogicalKeyboardKey.backspace);
      await settle(t);
      expect(ctrl.tab.path, dir);

      await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await settle(t);
      expect(ctrl.tab.path, joinPath(dir, 'sub'));

      final center = t.getCenter(find.byType(BrowserPage));
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse, buttons: kBackMouseButton);
      await mouse.down(center);
      await mouse.up();
      await settle(t);
      expect(ctrl.tab.path, dir, reason: 'botão voltar do mouse (só Windows/Linux)');

      final fwd = await t.createGesture(kind: PointerDeviceKind.mouse, buttons: kForwardMouseButton);
      await fwd.down(center);
      await fwd.up();
      await settle(t);
      expect(ctrl.tab.path, joinPath(dir, 'sub'));
    });

    testWidgets('na busca, Backspace apaga letra e Esc fecha a busca', (t) async {
      await pumpBrowser(t);
      await t.runAsync(() => ctrl.open(joinPath(dir, 'sub')));
      await t.pump();
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyF);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      await t.enterText(find.byType(TextField), 'ab');
      await t.sendKeyEvent(LogicalKeyboardKey.backspace);
      await settle(t);
      expect(ctrl.tab.path, joinPath(dir, 'sub'), reason: 'Backspace no campo não volta de pasta');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
    });
  });
}
