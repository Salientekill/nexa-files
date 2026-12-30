import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/map_tiles.dart';
import 'package:nexa_files/core/photo_map.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/photos/collage_page.dart';
import 'package:nexa_files/ui/photos/heic_page.dart';
import 'package:nexa_files/ui/photos/hide_faces_page.dart';
import 'package:nexa_files/ui/photos/id_photo_page.dart';
import 'package:nexa_files/ui/photos/photo_map_page.dart';
import 'package:nexa_files/ui/photos/qr_page.dart';

const _fixtures = 'test/fixtures/foto';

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

/// Um mapa que nunca tem internet: nenhum teste sai do computador.
class _NoTiles extends MapTiles {
  @override
  Future<Uint8List?> tile(int z, int x, int y) async => null;
}

void main() {
  late Directory dir;
  late List<String> photos;
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const paths = MethodChannel('plugins.flutter.io/path_provider'), native = MethodChannel('nexa/photos');
  final calls = <MethodCall>[];

  setUp(() {
    dir = Directory.systemTemp.createTempSync('nexa-foto');
    photos = [for (var i = 0; i < 4; i++) File('$_fixtures/semlugar.jpg').copySync('${dir.path}/foto$i.jpg').path];
    calls.clear();
    messenger
      ..setMockMethodCallHandler(paths, (_) async => dir.path)
      ..setMockMethodCallHandler(native, (call) async {
        calls.add(call);
        if (call.method == 'jpeg') {
          File('$_fixtures/semlugar.jpg').copySync((call.arguments as Map)['out'] as String);
        }
        return call.method == 'wifi' ? true : null;
      });
  });
  tearDown(() async {
    messenger
      ..setMockMethodCallHandler(paths, null)
      ..setMockMethodCallHandler(native, null);
    // No Windows a foto pode ainda estar sendo lida quando a tela já fechou.
    for (var i = 0; dir.existsSync() && i < 40; i++) {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<void> settle(WidgetTester t, [int times = 8]) async {
    for (var i = 0; i < times; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  void phone(WidgetTester t, [Size size = const Size(393, 851)]) {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await settle(t, 3);
    await t.pump(const Duration(seconds: 30)); // o índice espera um pouco antes de reler a pasta
  }

  testWidgets('nenhuma tela transborda no celular pequeno com letra grande', (t) async {
    phone(t, const Size(340, 620));
    for (final page in [
      CollagePage(paths: photos),
      HeicPage(paths: photos),
      IdPhotoPage(path: photos.first),
      HideFacesPage(path: photos.first),
      const QrPage(path: '$_fixtures/qr.jpg'),
    ]) {
      await t.pumpWidget(app(page, text: 1.6));
      await settle(t);
      expect(t.takeException(), isNull, reason: '$page');
      await close(t);
    }
  });

  testWidgets('montagem: arrastar troca de lugar, tocar escolhe, e o arquivo sai salvo', (t) async {
    phone(t);
    await t.pumpWidget(app(CollagePage(paths: photos)));
    await settle(t);
    final l = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text(l.collageHint), findsOneWidget);
    final cell = find.bySemanticsLabel(l.collagePhotoOf(1, 4)), last = find.bySemanticsLabel(l.collagePhotoOf(4, 4));
    String first() => (t.state(find.byType(CollagePage)) as dynamic).photos.first.path as String;
    expect(first(), endsWith('foto0.jpg'));
    await t.dragFrom(t.getCenter(cell), t.getCenter(last) - t.getCenter(cell));
    await t.pump();
    expect(find.text(l.collageHint), findsOneWidget, reason: 'arrastar não escolhe');
    expect(first(), endsWith('foto3.jpg'));
    await t.tapAt(t.getCenter(cell));
    await t.pump();
    expect(find.text(l.collageChange), findsOneWidget);
    await t.tap(find.text(l.greenRemove));
    await t.pump();
    expect(find.bySemanticsLabel(l.collagePhotoOf(3, 3)), findsOneWidget);
    await t.tap(find.text(l.save));
    for (var i = 0; i < 60 && !dir.listSync().any((f) => f.path.endsWith('.jpg') && f.path.contains('Montagem')); i++) {
      await settle(t, 5);
    }
    await settle(t, 5);
    expect(dir.listSync().map((f) => f.path).where((p) => p.contains('Montagem')), hasLength(1));
    await close(t);
  });

  testWidgets('HEIC: converte todas ao lado, sem trocar arquivo que já existe', (t) async {
    phone(t);
    final heic = [
      for (final n in ['a', 'b']) File('$_fixtures/lugar.heic').copySync('${dir.path}/$n.heic').path,
    ];
    File('${dir.path}/a.jpg').writeAsStringSync('meu');
    await t.pumpWidget(app(HeicPage(paths: heic)));
    await settle(t, 2);
    await t.tap(find.text('Converter 2'));
    await settle(t, 20);
    final names = [for (final f in dir.listSync()) f.path.split(RegExp(r'[\\/]')).last]..sort();
    expect(File('${dir.path}/a.jpg').readAsStringSync(), 'meu');
    expect(names, containsAll(['a (1).jpg', 'b.jpg', 'a.heic', 'b.heic']));
    expect(names.where((n) => n.contains('tmp')), isEmpty);
    await close(t);
  });

  testWidgets('QR Code: mostra a rede sem mostrar a senha', (t) async {
    phone(t);
    await t.pumpWidget(app(const QrPage(path: '$_fixtures/qr.jpg')));
    await settle(t, 30);
    expect(find.text('Rede Wi-Fi'), findsOneWidget);
    expect(find.textContaining('Casa da Ana'), findsOneWidget);
    expect(find.textContaining('s3nh'), findsNothing);
    await close(t);
  });

  testWidgets('mapa: grupos com a contagem e o crédito à vista; tocar mostra as fotos', (t) async {
    phone(t);
    PlacedPhoto at(int i, double lat, double lon) =>
        (item: AnalysisItem(path: photos[i], size: 1, modified: DateTime(2025, 1, i + 1)), lat: lat, lon: lon);
    PhotoCluster? shown;
    await t.pumpWidget(
      app(
        Scaffold(
          body: StatefulBuilder(
            builder: (context, set) => PhotoMap(
              photos: [at(0, -19.92, -43.94), at(1, -19.92, -43.94), at(2, -19.92, -43.94), at(3, -20.385, -43.503)],
              tiles: _NoTiles(),
              shown: shown,
              onShow: (c) => set(() => shown = c),
            ),
          ),
        ),
      ),
    );
    await settle(t, 3);
    expect(shown!.photos, hasLength(3), reason: 'começa pelo lugar com mais fotos');
    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('1 foto'));
    await t.pump();
    expect(shown!.photos, hasLength(1));
    await settle(t, 15); // as miniaturas terminam de abrir
    await t.pump(const Duration(seconds: 10));
    await close(t);
  });
}
