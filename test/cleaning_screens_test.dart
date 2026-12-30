import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/vault_attempts.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/clean/organize_page.dart';
import 'package:nexa_files/ui/vault/vault_attempts_card.dart';

Widget app(Widget page, {double text = 1}) => MaterialApp(
  locale: const Locale('pt'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
    child: child!,
  ),
  home: page,
);

void main() {
  late Directory tmp;
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const paths = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('limpeza-telas');
    messenger.setMockMethodCallHandler(paths, (_) async => tmp.path);
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(paths, null);
    tmp.deleteSync(recursive: true);
  });

  /// Deixa as leituras de verdade terminarem entre um quadro e outro.
  Future<void> until(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 100 && !ready(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  for (final text in [1.0, 2.0]) {
    testWidgets('organizar: mostra os grupos, move e desfaz (letra $text)', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = joinPath(tmp.path, 'Download');
      String put(String name) {
        final f = File(joinPath(dir, name))..createSync(recursive: true);
        f.setLastModifiedSync(DateTime(2026, 3, 4));
        return f.path;
      }

      final a = put('a.pdf'), b = put('b.xyz');
      await tester.pumpWidget(app(OrganizePage(dir: dir), text: text));
      await until(tester, () => find.text('Documentos').evaluate().isNotEmpty);
      expect(find.text('1 fica onde está'), findsOneWidget);
      await tester.tap(find.text('Organizar 1 arquivo'));
      await until(tester, () => !File(a).existsSync() && find.text('Desfazer').evaluate().isNotEmpty);
      expect(File(joinPath(joinPath(dir, 'Documentos'), 'a.pdf')).existsSync(), true);
      expect(File(b).existsSync(), true);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Desfazer'));
      await until(tester, () => File(a).existsSync() && find.text('Organizar 1 arquivo').evaluate().isNotEmpty);
      expect(File(a).existsSync(), true);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 10));
    });
  }

  testWidgets('cofre: o aviso aparece, mostra todas e some com Entendi', (tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 3; i++) {
        await VaultAttempts.failed(DateTime(2025, 6, 2, 21, 14 + i));
      }
    });
    await tester.pumpWidget(app(const Scaffold(body: Column(children: [VaultAttemptsCard()]))));
    await until(tester, () => find.text('Ver todas').evaluate().isNotEmpty);
    expect(find.text('3 tentativas com a senha errada'), findsOneWidget);
    expect(find.textContaining('entre 21:14 e 21:16'), findsOneWidget);
    await tester.tap(find.text('Ver todas'));
    await tester.pumpAndSettle();
    expect(find.text('21:15:00'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entendi'));
    await tester.pumpAndSettle();
    expect(find.text('Ver todas'), findsNothing);
    // Gravado: na próxima vez não aparece de novo.
    var fresh = 3;
    for (var i = 0; i < 100 && fresh > 0; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        // No Windows a leitura pode cair no meio da troca do arquivo, e então vem vazia.
        final r = await VaultAttempts.read();
        if (r.all.length == 3) fresh = r.fresh.length;
      });
    }
    expect(fresh, 0);
  });
}
