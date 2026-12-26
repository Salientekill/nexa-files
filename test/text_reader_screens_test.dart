import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/photo_text.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/text_reader/photo_text_page.dart';
import 'package:nexa_files/ui/text_reader/reader_common.dart';
import 'package:nexa_files/ui/text_reader/text_result_page.dart';

/// Uma linha para cada tarja preta da foto; o texto vem de [words], na ordem em que são lidas.
class _Engine implements TextEngine {
  _Engine(this.words);
  final List<String> words;
  int _next = 0;
  static final _codes = {
    for (var i = 0; i < 10; i++) '$i': i + 1,
    for (var i = 0; i < 26; i++) ...{String.fromCharCode(65 + i): i + 11, String.fromCharCode(97 + i): i + 37},
    ' ': 837,
  };

  @override
  Future<List<num>> detect(Float32List x, int h, int w) async => [for (var i = 0; i < w * h; i++) x[i] < 0 ? 1.0 : 0.0];
  @override
  Future<List<num>> read(Float32List x, int w) async {
    final word = words[_next++]; // as tarjas têm o mesmo tamanho: a amostra do sentido segue a ordem
    final out = Float32List(838 * word.length * 2);
    for (final (i, c) in word.split('').indexed) {
      out[838 * i * 2 + _codes[c]!] = 1;
      out[838 * (i * 2 + 1)] = 1;
    }
    return out;
  }

  @override
  Future<void> close() async {}
}

class _Reader extends TextReader {
  _Reader(this.words, {this.size = 0});
  final List<String> words;
  int size;
  int downloads = 0;
  bool fail = false;

  @override
  Future<int> missing() async => size;
  @override
  Future<void> download({required void Function(double) onProgress, required bool Function() cancelled}) async {
    downloads++;
    onProgress(.5);
    size = 0;
  }

  @override
  Future<TextEngine> open() async => fail ? throw const FormatException('x') : _Engine(words);
}

void main() {
  late Directory dir;
  late String path;
  final copied = <String>[];

  setUpAll(() async {
    dir = Directory.systemTemp.createTempSync('nexa_reader');
    path = '${dir.path}${Platform.pathSeparator}nota.png';
    final r = ui.PictureRecorder(), c = Canvas(r)..drawColor(Colors.white, BlendMode.src);
    for (var i = 0; i < 4; i++) {
      c.drawRect(Rect.fromLTWH(60, 60 + i * 60, 300, 20), Paint());
    }
    final img = await r.endRecording().toImage(420, 320);
    File(path).writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
  tearDownAll(() => dir.deleteSync(recursive: true));
  tearDown(() => TextReader.instance = const TextReader());

  Future<void> open(WidgetTester t, Widget home, {double scale = 1, Size size = const Size(390, 780)}) async {
    copied.clear();
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
      return null;
    });
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      ),
    );
    for (var i = 0; i < 12; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  /// O meio da linha [i], na tela.
  Offset lineAt(WidgetTester t, int i) {
    final r = t.getRect(find.byType(RawImage));
    return r.topLeft + Offset(210, 70 + i * 60) * (r.width / 420);
  }

  testWidgets('mostra as linhas, copia tudo, escolhe com toque e arrastando', (t) async {
    TextReader.instance = _Reader(['um', 'dois', 'tres', 'quatro']);
    await open(t, PhotoTextPage(path: path));
    expect(find.text('4 linhas'), findsOneWidget);
    await t.tap(find.text('Copiar tudo'));
    await t.pump();
    expect(find.text('Texto copiado'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(find.text('Copiar tudo'), findsOneWidget);
    expect(copied.single.split(RegExp(r'\n+')), ['um', 'dois', 'tres', 'quatro']);

    await t.tapAt(lineAt(t, 1));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('1 linha'), findsOneWidget);
    await t.tap(find.text('Copiar'));
    await t.pump();
    expect(copied.last, 'dois');
    await t.tap(find.text('Limpar'));
    await t.pump();

    final still = t.getRect(find.byType(RawImage));
    final g = await t.startGesture(lineAt(t, 1));
    for (var k = 1; k <= 6; k++) {
      await g.moveTo(Offset.lerp(lineAt(t, 1), lineAt(t, 3), k / 6)!);
      await t.pump();
    }
    await g.up();
    await t.pump();
    expect(find.text('3 linhas'), findsOneWidget);
    expect(t.getRect(find.byType(RawImage)), still, reason: 'a foto não se mexe embaixo do dedo');
    await t.tap(find.text('Copiar'));
    await t.pump();
    expect(copied.last.split(RegExp(r'\n+')), ['dois', 'tres', 'quatro']);
    expect(t.takeException(), isNull);
  });

  testWidgets('voltar com linhas marcadas só desmarca', (t) async {
    TextReader.instance = _Reader(['um', 'dois', 'tres', 'quatro']);
    await open(t, PhotoTextPage(path: path));
    await t.tapAt(lineAt(t, 0));
    await t.pump(const Duration(milliseconds: 400));
    await t.binding.handlePopRoute();
    await t.pump();
    expect(find.text('4 linhas'), findsOneWidget);
  });

  testWidgets('na primeira vez pergunta; recusar não baixa nem abre a leitura', (t) async {
    final reader = _Reader(['um', 'dois', 'tres', 'quatro'], size: 23441630);
    TextReader.instance = reader;
    await open(
      t,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(onPressed: () => photoTextFlow(context, path), child: const Text('ler')),
        ),
      ),
    );
    await t.tap(find.text('ler'));
    await t.pumpAndSettle();
    expect(find.text('Baixar o leitor de texto?'), findsOneWidget);
    await t.tap(find.text('Agora não'));
    await t.pumpAndSettle();
    expect([reader.downloads, find.byType(PhotoTextPage).evaluate().length], [0, 0]);
    await t.tap(find.text('ler'));
    await t.pumpAndSettle();
    await t.tap(find.text('Baixar'));
    for (var i = 0; i < 14; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(reader.downloads, 1);
    expect(find.text('4 linhas'), findsOneWidget);
  });

  testWidgets('falha oferece tentar de novo', (t) async {
    final reader = _Reader(['um', 'dois', 'tres', 'quatro'])..fail = true;
    TextReader.instance = reader;
    await open(t, PhotoTextPage(path: path));
    expect(find.text('Não deu certo. Tente de novo.'), findsOneWidget);
    reader.fail = false;
    await t.tap(find.byType(ReaderButton));
    for (var i = 0; i < 12; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('4 linhas'), findsOneWidget);
  });

  testWidgets('texto: atalhos aparecem, e sair depois de mudar pergunta', (t) async {
    await open(
      t,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const TextResultPage(
                  text: 'Fale (11) 5555-0142\n00190.50095 40144.816069 06809.350314 3 37370000000100',
                  name: 'nota',
                ),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(ActionChip, '(11) 5555-0142'), findsOneWidget);
    await t.tap(find.text('Copiar código do boleto'));
    await t.pump();
    expect(copied.last, '00190500954014481606906809350314337370000000100');
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 5)); // o aviso some
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'mudei');
    await t.pumpAndSettle();
    expect(find.byType(ActionChip), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Sair sem salvar?'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Copiar tudo'));
    await t.pump(const Duration(seconds: 3));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('abrir'), findsOneWidget, reason: 'já copiou: não há o que perder');
  });

  testWidgets('letra grande e tela estreita não estouram', (t) async {
    TextReader.instance = _Reader(['um', 'dois', 'tres', 'quatro']);
    await open(t, PhotoTextPage(path: path), scale: 2, size: const Size(320, 640));
    await t.tapAt(lineAt(t, 0));
    await t.pump(const Duration(milliseconds: 400));
    expect(t.takeException(), isNull);
    await open(
      t,
      const TextResultPage(text: 'a\nb', name: 'x'),
      scale: 2,
      size: const Size(320, 640),
    );
    expect(t.takeException(), isNull);
  });
}
