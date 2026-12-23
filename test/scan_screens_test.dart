import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/platform_bridge.dart';
import 'package:nexa_files/core/scan/scan_session.dart';
import 'package:nexa_files/core/scan/sheet_detect.dart';
import 'package:nexa_files/core/scan/sheet_render.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/home/hub_tools.dart';
import 'package:nexa_files/ui/scan/corners_page.dart';
import 'package:nexa_files/ui/scan/scan_camera_page.dart';
import 'package:nexa_files/ui/scan/scan_pages_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late String photo;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('scan_');
    final im = img.Image(width: 600, height: 800);
    img.fill(im, color: img.ColorRgb8(70, 60, 50));
    img.fillPolygon(
      im,
      vertices: [img.Point(120, 100), img.Point(480, 110), img.Point(500, 680), img.Point(100, 670)],
      color: img.ColorRgb8(235, 232, 225),
    );
    photo = '${tmp.path}/folha.jpg';
    File(photo).writeAsBytesSync(img.encodeJpg(im));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tmp.path,
    );
  });

  Widget app(Widget home) => MaterialApp(
    locale: const Locale('pt'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  group('foto automática', () {
    const a = [Point(.1, .1), Point(.9, .1), Point(.9, .9), Point(.1, .9)];
    const b = [Point(.3, .3), Point(.9, .1), Point(.9, .9), Point(.1, .9)];

    test('só com a folha parada, e uma vez por folha', () {
      final s = AutoShutter();
      var shots = 0;
      for (var i = 0; i < 40; i++) {
        if (s.onFrame(a)) shots++;
      }
      expect(shots, 1);
      for (var i = 0; i < 5; i++) {
        s.onFrame(null); // tirou a folha
      }
      for (var i = 0; i < 40; i++) {
        if (s.onFrame(a)) shots++;
      }
      expect(shots, 2);
    });

    test('mexendo não fotografa; tremida curta não repete a mesma folha', () {
      final s = AutoShutter();
      for (var i = 0; i < 40; i++) {
        expect(s.onFrame(i.isEven ? a : b), isFalse);
      }
      final t = AutoShutter();
      for (var i = 0; i < 10; i++) {
        t.onFrame(a);
      }
      t.onFrame(null);
      expect([for (var i = 0; i < 20; i++) t.onFrame(a)].contains(true), isFalse);
    });
  });

  test('o código da ferramenta não repete o de outra (a cor e o atalho salvo saem dele)', () {
    final ids = [for (final t in hubTools()) t.id];
    expect(ids.toSet().length, ids.length);
    expect(ids, containsAll(defaultHomeTools));
  });

  test('sessão: acha a folha, troca filtro, ordena, exporta nos três tamanhos e limpa ao fechar', () async {
    final s = await ScanSession.open();
    final one = await s.add(photo), two = await s.add(photo);
    expect(one.found, isNotNull);
    expect(one.preview, isNotNull);
    s.move(two, 0);
    expect(s.pages, [two, one]);
    two.filter = ScanFilter.blackWhite;
    await s.update(two);
    final high = await s.export(ScanQuality.high), small = await s.export(ScanQuality.small);
    expect(high.length, 2);
    expect(high.first.$3 / high.first.$2, closeTo(sqrt2, .2));
    expect(small.last.$1.length, lessThanOrEqualTo(high.last.$1.length));
    s.retake = one;
    final again = await s.add(photo);
    expect(s.pages, [two, again]);
    final dir = Directory('${(await appTempDir()).path}/scan');
    expect(dir.listSync(), isNotEmpty);
    s.close();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(dir.listSync(), isEmpty);
  });

  testWidgets('páginas: conta, exclui e desfaz', (t) async {
    late ScanSession s;
    await t.runAsync(() async {
      s = await ScanSession.open();
      await s.add(photo);
      await s.add(photo);
      await s.export(ScanQuality.high);
    });
    await t.pumpWidget(app(ScanPagesPage(session: s, dir: tmp.path)));
    await t.pump();
    expect(find.text('2 páginas'), findsOneWidget);
    await t.tap(find.byType(PopupMenuButton<VoidCallback>).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Excluir'));
    await t.pumpAndSettle();
    expect(find.text('1 página'), findsOneWidget);
    await t.tap(find.text('Desfazer'));
    await t.pump();
    expect(find.text('2 páginas'), findsOneWidget);
    await t.runAsync(() async {
      await s.export(ScanQuality.high);
      s.close();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
  });

  testWidgets('ajustar: arrastar o canto muda o quadrilátero e Folha inteira usa a foto toda', (t) async {
    final page = ScanPage(photo, const [
      Point(.2, .2),
      Point(.8, .2),
      Point(.8, .8),
      Point(.2, .8),
    ], ScanFilter.document);
    (Quad, int)? result;
    await t.pumpWidget(
      app(
        Builder(
          builder: (c) => TextButton(
            onPressed: () async =>
                result = await Navigator.of(c)
                    .push<(Quad, int)>(MaterialPageRoute(builder: (_) => CornersPage(page: page))),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    Future<void> open() async {
      await t.tap(find.text('abrir'));
      await t.pump();
      // A foto abre fora do relógio do teste.
      for (var i = 0; i < 60 && find.byType(RotatedBox).evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
      await t.pumpAndSettle();
    }

    await open();
    final box = t.getRect(find.descendant(of: find.byType(RotatedBox), matching: find.byType(GestureDetector)));
    await t.dragFrom(box.topLeft + Offset(box.width * .2, box.height * .2), const Offset(-40, -40));
    await t.pump();
    await t.tap(find.text('Pronto'));
    await t.pumpAndSettle();
    expect(result!.$1[0].x, lessThan(.2));
    expect(result!.$1[2], const Point(.8, .8));

    await open();
    await t.tap(find.text('Folha inteira'));
    await t.pump();
    expect(find.text('Folha detectada'), findsOneWidget);
    await t.tap(find.text('Pronto'));
    await t.pumpAndSettle();
    expect(result!.$1, fullQuad);
  });
}
