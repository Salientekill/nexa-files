import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/installed_apk.dart';
import 'package:nexa_files/core/print_layout.dart';
import 'package:nexa_files/core/recorder.dart';
import 'package:nexa_files/core/search_filter.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/analysis/when_sheet.dart';
import 'package:nexa_files/ui/home/installed_apk_card.dart';
import 'package:nexa_files/ui/recorder/recorder_page.dart';
import 'package:nexa_files/ui/tips.dart';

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

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const paths = MethodChannel('plugins.flutter.io/path_provider'), native = MethodChannel('nexa/recorder');
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('facilidade');
    messenger.setMockMethodCallHandler(paths, (_) async => tmp.path);
  });
  tearDown(() {
    messenger
      ..setMockMethodCallHandler(paths, null)
      ..setMockMethodCallHandler(native, null);
    tmp.deleteSync(recursive: true);
  });

  test('instalador que sobrou: só o do app que acabou de entrar', () async {
    const apps = MethodChannel('nexa/apps');
    final now = DateTime(2026, 12, 30, 12);
    String put(String name) => (File(joinPath(tmp.path, name))..writeAsStringSync('12345')).path;
    final fresh = put('novo.apk'), old = put('velho.apk'), secret = put('oculto.apk');
    put('foto.jpg');
    late List<Object?> asked;
    messenger.setMockMethodCallHandler(apps, (call) async {
      asked = (call.arguments as Map)['paths'] as List<Object?>;
      return [
        for (final (path, at) in [
          (old, now.subtract(const Duration(days: 3))),
          (fresh, now.subtract(const Duration(minutes: 2))),
        ])
          {'path': path, 'label': 'App', 'updated': at.millisecondsSinceEpoch},
      ];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(apps, null));
    final found = await leftoverApks(tmp.path, now: now, hidden: [secret]);
    expect(asked.toSet(), {fresh, old});
    expect((found.single.path, found.single.size), (fresh, 5));
    expect(await leftoverApks(joinPath(tmp.path, 'nada'), now: now), isEmpty);
  });

  testWidgets('pergunta do instalador: manter some e não volta', (tester) async {
    const apps = MethodChannel('nexa/apps');
    final apk = File(joinPath(tmp.path, 'a.apk'))..writeAsStringSync('x');
    final at = DateTime.now().millisecondsSinceEpoch;
    messenger.setMockMethodCallHandler(
      apps,
      (_) async => [
        {'path': apk.path, 'label': 'Corrida', 'updated': at},
      ],
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(apps, null);
      AppState.instance.keptApks = const [];
    });
    await tester.pumpWidget(app(Scaffold(body: InstalledApkCard(dir: tmp.path))));
    for (var i = 0; i < 60 && find.text('Manter').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    expect(find.text('Corrida foi instalado'), findsOneWidget);
    await tester.tap(find.text('Manter'));
    await tester.pump();
    expect(find.text('Manter'), findsNothing);
    expect(AppState.instance.keptApks, hasLength(1));
    expect(apk.existsSync(), isTrue);
  });

  group('datas', () {
    testWidgets('rótulo curto e sem dúvida', (tester) async {
      late AppLocalizations l;
      appLocale = const Locale('pt');
      await tester.pumpWidget(
        app(
          Builder(
            builder: (c) {
              l = c.l10n;
              return const SizedBox();
            },
          ),
        ),
      );
      String label(DateTime a, DateTime b) => daysLabel((from: a, to: b), l, 'pt');
      expect(label(DateTime(2026, 3), DateTime(2026, 3, 10)), '1 a 10 mar 2026');
      expect(label(DateTime(2026, 2, 28), DateTime(2026, 3, 3)), '28 fev a 3 mar 2026');
      expect(label(DateTime(2025, 12, 30), DateTime(2026, 1, 2)), '30 dez 2025 a 2 jan 2026');
      expect(label(DateTime(2026, 3, 5), DateTime(2026, 3, 5)), '5 mar 2026');
      expect(label(DateTime(2026, 3), DateTime(2026, 3, 31)), 'março de 2026');
      expect(label(DateTime(2025), DateTime(2025, 12, 31)), '2025');
    });

    for (final text in [1.0, 2.0]) {
      testWidgets('escolher de um dia a outro (letra $text)', (tester) async {
        phone(tester);
        DayRange? got;
        await tester.pumpWidget(
          app(
            Scaffold(
              body: Builder(
                builder: (c) => TextButton(
                  onPressed: () async => got = await showModalBottomSheet<DayRange>(
                    context: c,
                    isScrollControlled: true,
                    builder: (_) => WhenSheet(today: DateTime(2026, 3, 20)),
                  ),
                  child: const Text('abrir'),
                ),
              ),
            ),
            text: text,
          ),
        );
        await tester.tap(find.text('abrir'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final d in ['10', '1']) {
          await tester.ensureVisible(find.text(d));
          await tester.tap(find.text(d));
          await tester.pumpAndSettle();
        }
        final go = find.textContaining('Buscar de 1 a 10 de março');
        await tester.ensureVisible(go);
        await tester.tap(go);
        await tester.pumpAndSettle();
        expect(got, (from: DateTime(2026, 3), to: DateTime(2026, 3, 10)));
      });
    }
  });

  group('impressão', () {
    test('as fotos cabem na folha e não se cobrem', () {
      for (final paper in PrintPaper.values) {
        for (final per in printPerSheet) {
          final s = printSheet(paper, per);
          expect(s.cells.length, per);
          final page = ui.Rect.fromLTWH(0, 0, s.width.toDouble(), s.height.toDouble()).inflate(1);
          for (final (i, a) in s.cells.indexed) {
            expect(page.contains(a.topLeft) && page.contains(a.bottomRight), isTrue, reason: '$paper $per');
            for (final b in s.cells.skip(i + 1)) {
              expect(a.overlaps(b), isFalse);
            }
          }
        }
      }
    });

    test('uma foto só enche a folha; várias se dividem', () {
      expect(printPages(['a'], 4), [
        ['a', 'a', 'a', 'a'],
      ]);
      expect(printPages([1, 2, 3, 4, 5], 4), [
        [1, 2, 3, 4],
        [5],
      ]);
    });
  });

  test('marcas da gravação: seguem o arquivo renomeado por outro app', () async {
    final a = joinPath(tmp.path, 'a.m4a');
    File(a).writeAsBytesSync(List.filled(1234, 1));
    await RecordingMarks.save(a, const [RecordingMark(Duration(seconds: 72), 'Preço combinado')], size: 1234);
    File(a).renameSync(joinPath(tmp.path, 'b.m4a'));
    final all = await RecordingMarks.list(tmp.path);
    expect(baseName(all.single.path), 'b.m4a');
    expect(all.single.marks.single.name, 'Preço combinado');
    expect((await RecordingMarks.of(all.single.path)).single.at, const Duration(seconds: 72));
    expect(recordingName('Gravação', DateTime(2026, 1, 2, 3, 4)), 'Gravação 2026-01-02 03h04.m4a');
  });

  testWidgets('gravador: mostra o que está gravando, marca e pausa', (tester) async {
    phone(tester);
    var on = true, paused = false;
    Map<String, Object?> state() => {
      'on': on, 'paused': paused, 'saving': false, 'ms': 72000, 'path': joinPath(tmp.path, 'g.m4a'), 'level': 9000, //
    };
    messenger.setMockMethodCallHandler(native, (call) async {
      if (call.method == 'pause') paused = !paused;
      return call.method == 'recover' ? <String>[] : state();
    });
    await tester.pumpWidget(app(const RecorderPage()));
    for (var i = 0; i < 20 && find.text('Gravando').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Gravando'), findsOneWidget);
    expect(find.text('01:12'), findsOneWidget);
    await tester.tap(find.byTooltip('Marcar este momento'));
    await tester.pump();
    expect(find.text('Marca 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text('Em pausa'), findsOneWidget);
    // Parou pela notificação.
    on = false;
    await messenger.handlePlatformMessage(
      native.name,
      native.codec.encodeMethodCall(MethodCall('changed', state())),
      (_) {},
    );
    await tester.pump();
    expect(find.text('Marca 1'), findsNothing);
    expect(find.text('Gravação salva.'), findsOneWidget);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(seconds: 10));
  });

  for (final text in [1.0, 2.0]) {
    testWidgets('boas-vindas: três telas, e dá para pular (letra $text)', (tester) async {
      phone(tester);
      var done = 0;
      await tester.pumpWidget(app(IntroPage(onDone: () => done++), text: text));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Pular'));
      expect(done, 1);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Continuar'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Começar'));
      expect(done, 2);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('dicas: uma por vez, cada uma uma vez só', (tester) async {
    final state = AppState.instance..tipsSeen = const [];
    TipCard.reset();
    addTearDown(() {
      state.tipsSeen = null;
      TipCard.reset();
    });
    const both = Scaffold(body: Column(children: [TipCard(Tip.photos), TipCard(Tip.dates)]));
    await tester.pumpWidget(app(both));
    expect(find.text('Entendi'), findsOneWidget);
    await tester.tap(find.text('Entendi'));
    await tester.pump();
    expect(find.text('Entendi'), findsNothing); // a outra fica para a próxima abertura
    TipCard.reset();
    await tester.pumpWidget(app(const SizedBox()));
    await tester.pumpWidget(app(both));
    expect(find.textContaining('Quando'), findsOneWidget);
  });
}
