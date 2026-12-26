import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/app_lock.dart';
import 'package:nexa_files/ui/quick_tiles_page.dart';

void main() {
  const channel = MethodChannel('nexa/platform');
  final added = <String>{};
  var canAsk = true, accept = true;
  final asked = <String>[];

  Future<void> open(WidgetTester t, {double scale = 1}) async {
    asked.clear();
    t.view
      ..physicalSize = const Size(360, 1700)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'tiles') return {'canAsk': canAsk, 'added': added.toList()};
      if (call.method != 'tileAsk') return null;
      final tile = (call.arguments as Map)['tile'] as String;
      asked.add(tile);
      if (accept) added.add(tile);
      return accept;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const QuickTilesPage(),
      ),
    );
    await t.pumpAndSettle();
  }

  setUp(() {
    added.clear();
    canAsk = accept = true;
  });

  testWidgets('pede ao Android e mostra o que já está no painel', (t) async {
    added.add('scan');
    await open(t);
    expect(find.text('No painel'), findsOneWidget);
    expect(find.text('Pôr no painel'), findsNWidgets(3));
    await t.tap(find.text('Pôr no painel').first);
    await t.pumpAndSettle();
    expect(asked, ['pc']);
    expect(find.text('No painel'), findsNWidgets(2));
  });

  testWidgets('recusado: explica o outro jeito', (t) async {
    accept = false;
    await open(t);
    await t.tap(find.text('Pôr no painel').first);
    await t.pump();
    await t.pump();
    expect(find.textContaining('O botão não foi posto'), findsOneWidget);
    expect(find.text('Pôr no painel'), findsNWidgets(4));
  });

  testWidgets('Android antigo: sem botão, com a explicação; letra grande não estoura', (t) async {
    canAsk = false;
    await open(t, scale: 2);
    expect(find.text('Pôr no painel'), findsNothing);
    await t.scrollUntilVisible(find.textContaining('quem põe o botão é você'), 200);
    expect(t.takeException(), isNull);
    canAsk = true;
    await open(t, scale: 2);
    expect(t.takeException(), isNull);
  });

  test('o que veio do painel espera o desbloqueio do app', () async {
    addTearDown(() => AppLock.covered.value = false);
    await AppLock.whenOpen(); // aberto: segue direto
    AppLock.covered.value = true;
    var ran = false;
    final wait = AppLock.whenOpen().then((_) => ran = true);
    await Future<void>.delayed(Duration.zero);
    expect(ran, isFalse);
    AppLock.covered.value = false;
    await wait;
    expect(ran, isTrue);
  });
}
