import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/file_kinds.dart';
import 'package:nexa_files/core/file_memo.dart';
import 'package:nexa_files/core/photo_index.dart';
import 'package:nexa_files/core/photo_text.dart';
import 'package:nexa_files/core/search_filter.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/analysis/items_page.dart';

class _Engine implements TextEngine {
  _Engine({this.onRead, this.broken = false});
  final void Function()? onRead;
  final bool broken;
  bool closed = false;

  @override
  Future<List<num>> detect(Float32List x, int h, int w) async =>
      broken ? throw PlatformException(code: 'motor') : [for (var i = 0; i < w * h; i++) x[i] < 0 ? 1.0 : 0.0];
  @override
  Future<List<num>> read(Float32List x, int w) async {
    onRead?.call();
    return Float32List(838 * 3)
      ..[11] = 1
      ..[838] = 1
      ..[838 * 2 + 12] = 1; // "AB"
  }

  @override
  Future<void> close() async => closed = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late String store;
  String at(String p) => [dir.path, ...p.split('/')].join(Platform.pathSeparator);

  /// Arquivo com cara de foto (o conteúdo não importa para a busca).
  File fake(String p, {int size = 20000, DateTime? when}) => File(at(p))
    ..createSync(recursive: true)
    ..writeAsBytesSync(Uint8List(size))
    ..setLastModifiedSync(when ?? DateTime(2026, 12, 1));

  void know(File f, List<String> lines) {
    final st = f.statSync();
    FileMemo.append(store, 'fototexto', [
      (
        f.path,
        (
          st.size,
          st.modified.millisecondsSinceEpoch,
          [
            for (final (i, l) in lines.indexed) [l, 0, i * 100, 5000, i * 100, 5000, i * 100 + 50, 0, i * 100 + 50],
          ],
        ),
      ),
    ]);
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('nexa_fotos');
    store = (Directory(at('guardado'))..createSync()).path;
  });
  tearDown(() {
    PhotoIndex.config = const PhotoIndexConfig();
    PhotoIndex.testDir = null;
    dir.deleteSync(recursive: true);
  });

  test('lista: só fotos, novas primeiro, sem ícones, pastas com ponto nem ocultas; pasta repetida conta uma vez', () {
    fake('f/velha.jpg', when: DateTime(2026));
    fake('f/sub/nova.PNG', when: DateTime(2026, 5));
    fake('f/icone.png', size: 900);
    fake('f/texto.txt');
    fake('f/.thumbs/a.jpg');
    fake('f/oculta/b.jpg');
    final names = [
      for (final p in listPhotos([at('f'), at('f/sub'), at('nao_existe')], [at('f/oculta')]))
        p.path.split(Platform.pathSeparator).last,
    ];
    expect(names, ['nova.PNG', 'velha.jpg']);
  });

  test('busca: sem acento, todas as palavras, com o trecho e os cantos da linha achada', () {
    know(fake('f/IMG_1.jpg', when: DateTime(2026, 3)), ['CONDOMÍNIO JARDIM', 'Aviso de cobrança', 'Valor 10']);
    know(fake('f/IMG_2.jpg', when: DateTime(2026, 6)), ['Reunião do condomínio']);
    know(fake('f/IMG_3.jpg'), []);
    final found = searchPhotoTexts(store, dir.path, 'condominio');
    expect(found.map((i) => i.name), ['IMG_2.jpg', 'IMG_1.jpg'], reason: 'mais nova primeiro');
    expect(found.last.snippet, 'CONDOMÍNIO JARDIM · Aviso de cobrança');
    expect(found.last.marks, [
      [0, 0, .5, 0, .5, .005, 0, .005],
    ]);
    expect(searchPhotoTexts(store, dir.path, 'cobranca condominio').single.name, 'IMG_1.jpg');
    expect(searchPhotoTexts(store, dir.path, 'condominio praia'), isEmpty);
    expect(searchPhotoTexts(store, dir.path, 'c'), isEmpty, reason: 'uma letra acharia tudo');
    expect(searchPhotoTexts(store, at('outra'), 'condominio'), isEmpty);
  });

  test('busca: pula a que o nome já acha, a oculta, a apagada e a que mudou; respeita os filtros', () {
    know(fake('f/conta.jpg'), ['conta de luz']);
    know(fake('f/a.jpg'), ['conta de água']);
    know(fake('f/oculta/b.jpg'), ['conta']);
    final gone = fake('f/c.jpg'), changed = fake('f/d.jpg');
    know(gone, ['conta']);
    know(changed, ['conta']);
    gone.deleteSync();
    changed.writeAsBytesSync(Uint8List(30000));
    List<String> names(SearchFilter f) => [
      for (final i in searchPhotoTexts(store, dir.path, 'conta', filter: f, hidden: [at('f/oculta')])) i.name,
    ];
    expect(names(const SearchFilter()), ['a.jpg']);
    expect(names(const SearchFilter(kind: FileKind.image)), ['a.jpg']);
    expect(names(const SearchFilter(kind: FileKind.video)), isEmpty);
    expect(names(SearchFilter(tag: 1, tagged: {at('f/conta.jpg')})), isEmpty);
  });

  test('foto movida pelo app leva o texto junto', () {
    final f = fake('f/a.jpg');
    know(f, ['recibo']);
    Directory(at('g')).createSync();
    f.renameSync(at('g/a.jpg'));
    movePhotoTexts(store, {at('f'): at('g')});
    expect(searchPhotoTexts(store, dir.path, 'recibo').single.path, at('g/a.jpg'));
  });

  test('foto que foi para o cofre: o texto lido sai do disco, também o do lugar antigo; as outras ficam', () async {
    know(fake('f/rg.jpg'), ['registro geral']);
    know(fake('h/nota.jpg'), ['recibo']);
    Directory(at('g')).createSync();
    File(at('f/rg.jpg')).renameSync(at('g/rg.jpg'));
    movePhotoTexts(store, {at('f'): at('g')});
    String saved() => File(FileMemo.pathOf(store, 'fototexto')).readAsStringSync();

    await forgetPhotoTexts(store, [at('g')]);
    expect(saved(), contains('registro geral'), reason: 'a foto ainda está lá');
    File(at('g/rg.jpg')).deleteSync(); // o cofre apaga a original
    await forgetPhotoTexts(store, [at('g')]);
    expect(saved(), isNot(contains('registro geral')));
    expect(searchPhotoTexts(store, dir.path, 'recibo').single.path, at('h/nota.jpg'));
  });

  test('leitura: grava cada foto, não repete, marca a estragada e para quando mandam', () async {
    final r = ui.PictureRecorder(), c = Canvas(r)..drawColor(Colors.white, BlendMode.src);
    c.drawRect(const Rect.fromLTWH(60, 60, 200, 20), Paint());
    final img = await r.endRecording().toImage(420, 320);
    final png = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    for (final (i, n) in ['1', '2', '3'].indexed) {
      File(at('f/$n.png'))
        ..createSync(recursive: true)
        ..writeAsBytesSync([...png, ...Uint8List(20000)])
        ..setLastModifiedSync(DateTime(2026, 1 + i));
    }
    fake('f/estragada.png', when: DateTime(2025));
    final config = PhotoIndexConfig(on: true, dirs: [at('f')]);

    var stop = false;
    final first = _Engine(onRead: () => stop = true);
    expect(await readPendingPhotos(store, config, () async => first, stopped: () => stop), 0);
    expect(first.closed, isTrue);
    expect((await countPhotos(store, config)).done, 0, reason: 'a foto pela metade não vale');

    await expectLater(
      readPendingPhotos(store, config, () async => _Engine(broken: true), stopped: () => false),
      throwsA(isA<PlatformException>()),
    );
    expect((await countPhotos(store, config)).done, 0, reason: 'motor com defeito não marca foto como lida');

    expect(await readPendingPhotos(store, config, () async => _Engine(), stopped: () => false), 4);
    expect(await countPhotos(store, config), (total: 4, done: 4));
    var opened = false;
    expect(
      await readPendingPhotos(store, config, () async {
        opened = true;
        return _Engine();
      }, stopped: () => false),
      0,
    );
    expect(opened, isFalse, reason: 'nada a ler: nem abre o motor');
    final hit = searchPhotoTexts(store, dir.path, 'ab').first;
    expect(hit.name, '3.png');
    expect(hit.marks.single.first, closeTo(60 / 420, .05));
  });

  test('destaque: junta o que encosta e ignora acento; config estragada fica desligada', () {
    expect(wordRanges('Taxa do CONDOMÍNIO e condomínio', 'condominio'), [(8, 18), (21, 31)]);
    expect(wordRanges('abcabc', 'abc bca'), [(0, 6)]);
    expect(wordRanges('abc', ''), isEmpty);
    expect(PhotoIndexConfig.fromJson('x').on, isFalse);
    final c = PhotoIndexConfig.fromJson({
      'on': true,
      'dirs': ['/a', 3],
    });
    expect(c.on, isTrue);
    expect(c.dirs, ['/a']);
  });

  testWidgets('na busca, as duas partes têm título e o trecho aparece', (t) async {
    fake('f/Condomínio dezembro.txt');
    know(fake('f/IMG_1.jpg'), ['CONDOMÍNIO JARDIM', 'Aviso']);
    PhotoIndex.testDir = store;
    PhotoIndex.config = PhotoIndexConfig(on: true, dirs: [at('f')]);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ItemsPage.search(dir.path, 'condominio'),
      ),
    );
    for (var i = 0; i < 25 && find.text('IMG_1.jpg').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('No nome'), findsOneWidget);
    expect(find.text('No texto das fotos'), findsOneWidget);
    expect(find.text('CONDOMÍNIO JARDIM · Aviso', findRichText: true), findsOneWidget);
    expect(
      t.getTopLeft(find.text('Condomínio dezembro.txt')).dy,
      lessThan(t.getTopLeft(find.text('No texto das fotos')).dy),
    );
    expect(t.takeException(), isNull);
  });
}
