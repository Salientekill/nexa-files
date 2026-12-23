import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Ink;
import 'package:nexa_files/core/ink.dart';
import 'package:nexa_files/core/saved_inks.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/sign/sign_draw_page.dart';
import 'package:nexa_files/ui/sign/sign_page.dart';
import 'package:nexa_files/ui/sign/sign_sheets.dart';

const _ink = Ink([
  [InkPoint(.1, .1, .02), InkPoint(.9, .3, .02)],
], .4);

SignMark _mark({int page = 0, double x = .5, double y = .5, double width = .3}) =>
    SignMark(id: 0, page: page, x: x, y: y, width: width, aspect: .4, color: 0x111111, ink: _ink);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SavedInks.instance.reset();
  });

  Widget app(Widget home) => MaterialApp(
    locale: const Locale('pt'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  test('marca nunca sai da página, nem movendo nem aumentando', () {
    final s = SignMarks()..add(_mark());
    final id = s.selected!.id;
    s.place(id, .7, dx: 5, dy: 5);
    expect(s.selected!.x, closeTo(.7, 1e-9));
    expect(s.selected!.y, closeTo(1 - .3 * .4 * .7, 1e-9));
    s.place(id, .7, grow: 9);
    expect((s.selected!.x, s.selected!.width), (0, 1));
    s.place(id, .7, grow: -9);
    expect(s.selected!.width, .03);
  });

  test('marca nova não cai em cima de outra', () {
    final s = SignMarks()..add(_mark(y: .4));
    final next = s.beside(_mark(y: .42), .7);
    expect(next.y, closeTo(.4 + .3 * .4 * .7 + .02, 1e-9));
    expect(s.beside(_mark(page: 1), .7).y, .5, reason: 'outra página');
  });

  test('desfazer volta um passo por vez; repetir não duplica', () {
    final s = SignMarks()..add(_mark());
    s
      ..checkpoint()
      ..place(s.selected!.id, .7, dx: .1)
      ..place(s.selected!.id, .7, dx: .1);
    s.repeat(s.selected!, {0, 1, 2}, (_) => .7);
    expect([for (final m in s.items) m.page], [0, 1, 2]);
    s.repeat(s.selected!, {0, 1, 2, 3}, (_) => .7);
    expect([for (final m in s.items) m.page], [0, 1, 2, 3]);
    s
      ..undo()
      ..undo();
    expect(s.items.length, 1);
    expect(s.items.single.x, closeTo(.7, 1e-9));
    s.undo();
    expect(s.items.single.x, .5);
    s.undo();
    expect(s.items, isEmpty);
    expect(s.canUndo, isFalse);
  });

  test('assinatura guardada volta depois de reabrir e some ao excluir', () async {
    await SavedInks.instance.add(_ink, initials: true, color: 0x1B3FA8);
    SavedInks.instance.reset();
    await SavedInks.instance.load();
    final s = SavedInks.instance.items.single;
    expect((s.initials, s.color, '${s.ink}'), (true, 0x1B3FA8, '$_ink'));
    await SavedInks.instance.remove(s);
    SavedInks.instance.reset();
    await SavedInks.instance.load();
    expect(SavedInks.instance.items, isEmpty);
  });

  test('cofre corrompido não impede de assinar', () async {
    FlutterSecureStorage.setMockInitialValues({'pdf-signatures': '{quebrado'});
    await SavedInks.instance.load();
    expect(SavedInks.instance.items, isEmpty);
  });

  test('medidas do texto e o desenho dele com a cor e o fundo certos', () async {
    final m = measureMarkText('Data');
    expect(m.height, closeTo(1.2, .05));
    expect(m.baseline, inInclusiveRange(.6, .95));
    final p = await pictureOfText('山', 0x1B3FA8);
    expect(p.bgra.length, p.width * p.height * 4);
    expect(p.bgra.sublist(0, 4), [0, 0, 0, 0]);
    final i = Iterable<int>.generate(p.width * p.height).firstWhere((i) => p.bgra[i * 4 + 3] == 255);
    expect(p.bgra.sublist(i * 4, i * 4 + 3), [0xA8, 0x3F, 0x1B]);
  });

  for (final (name, size) in [('em pé', const Size(360, 760)), ('deitado', const Size(760, 360))]) {
    testWidgets('desenhar $name: risca, desfaz, guarda como rubrica e devolve', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      ({Ink ink, int color, bool initials})? result;
      await t.pumpWidget(
        app(
          Builder(
            builder: (c) =>
                TextButton(onPressed: () async => result = await drawSignature(c), child: const Text('abrir')),
          ),
        ),
      );
      await t.tap(find.text('abrir'));
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
      final canvas = t.getRect(find.descendant(of: find.byType(SignDrawPage), matching: find.byType(ClipRRect)).first);
      await t.dragFrom(canvas.center, const Offset(60, -30));
      await t.dragFrom(canvas.center, const Offset(-60, -10));
      await t.pump();
      await t.tap(find.byTooltip('Desfazer'));
      await t.ensureVisible(find.text('Rubrica'));
      await t.tap(find.text('Rubrica'));
      await t.pump();
      await t.tap(find.text('Usar'));
      await t.pumpAndSettle();
      expect(result!.initials, isTrue);
      expect(result!.color, inkColors.last);
      expect(result!.ink.strokes.length, 1);
      expect(SavedInks.instance.items.single.initials, isTrue);
    });
  }

  testWidgets('folha de escolher: guardadas, data e excluir com confirmação', (t) async {
    await SavedInks.instance.add(_ink, initials: false, color: 0x111111);
    SignPick? pick;
    await t.pumpWidget(
      app(
        Builder(
          builder: (c) => TextButton(
            onPressed: () async => pick = await showSignSheet(c, today: '22/12/2026'),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    expect(find.text('22/12/2026'), findsOneWidget);
    await t.tap(find.text('Data de hoje'));
    await t.pumpAndSettle();
    expect(pick, isA<SignPickDate>());

    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Excluir'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Excluir'));
    await t.pumpAndSettle();
    expect(SavedInks.instance.items, isEmpty);
  });
}
