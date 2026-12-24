import 'dart:io';

import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/tags.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/tags/tag_page.dart';
import 'package:nexa_files/ui/tags/tag_widgets.dart';
import 'package:nexa_files/ui/tags/tags_page.dart';

void main() {
  final tags = Tags.instance;
  late Directory dir;
  late String a, b;

  setUp(() {
    tags.reset();
    dir = Directory.systemTemp.createTempSync('nexa_tagui');
    a = (File('${dir.path}${Platform.pathSeparator}a.txt')..writeAsStringSync('1')).path;
    b = (File('${dir.path}${Platform.pathSeparator}b.txt')..writeAsStringSync('22')).path;
  });
  tearDown(() {
    tags.reset();
    dir.deleteSync(recursive: true);
  });

  Future<BuildContext> open(WidgetTester t, {Widget? home, double scale = 1, Size size = const Size(390, 780)}) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home ?? const Scaffold(body: SizedBox.expand()),
      ),
    );
    await t.pump();
    return t.element(find.byType(Scaffold).first);
  }

  Future<void> disk(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pumpAndSettle();
    }
  }

  bool? boxOf(WidgetTester t, String name) =>
      t.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, name)).value;

  testWidgets('a folha mostra traço no que só alguns têm e grava só em "Pronto"', (t) async {
    final red = tags.create('Importante', 0xF43F5E), blue = tags.create('Trabalho', 0x3B82F6);
    await t.runAsync(() => tags.apply([a], {red.id: true}));
    final context = await open(t);
    showTagSheet(context, [a, b]).ignore();
    await t.pumpAndSettle();
    expect(find.text('Etiquetas de 2 itens'), findsOneWidget);
    expect([boxOf(t, 'Importante'), boxOf(t, 'Trabalho')], [null, false]);
    await t.tap(find.text('Trabalho'));
    await t.pump();
    expect(boxOf(t, 'Trabalho'), isTrue);
    expect(tags.of(b), isEmpty);
    await t.tap(find.text('Pronto'));
    await disk(t);
    expect(find.text('Pronto'), findsNothing);
    expect(tags.of(a), [red, blue], reason: 'o traço não tocado fica como estava');
    expect(tags.of(b), [blue]);
  });

  testWidgets('criar: avisa nome repetido, escolhe a cor e já marca', (t) async {
    tags.create('Casa', tagColors[0]);
    final context = await open(t);
    showTagSheet(context, [a]).ignore();
    await t.pumpAndSettle();
    await t.tap(find.text('Nova etiqueta'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'casa');
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(find.text('Já existe uma etiqueta com esse nome'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Imposto 2026');
    await t.tap(find.bySemanticsLabel('Amarelo'));
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(tags.all.last.color, 0xF59E0B);
    expect(boxOf(t, 'Imposto 2026'), isTrue);
  });

  testWidgets('a tela da etiqueta lista, busca, tira a etiqueta e desfaz', (t) async {
    final red = tags.create('Importante', 0xF43F5E);
    await t.runAsync(() => tags.apply([a, b], {red.id: true}));
    await open(t, home: TagPage(red.id));
    await disk(t);
    expect(find.textContaining('2 itens · 3 B'), findsOneWidget);
    expect(find.text('Copiar todos'), findsOneWidget);
    await t.tap(find.byTooltip('Buscar'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'b.');
    await t.pumpAndSettle();
    expect([find.text('a.txt').evaluate().length, find.text('b.txt').evaluate().length], [0, 1]);
    await t.longPress(find.text('b.txt'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Tirar desta etiqueta'));
    await disk(t);
    expect(tags.of(b), isEmpty);
    await t.tap(find.text('Desfazer'));
    await disk(t);
    expect(tags.of(b), [red]);
  });

  testWidgets('editar etiquetas: excluir pergunta, mantém o arquivo e desfaz', (t) async {
    final red = tags.create('Importante', 0xF43F5E);
    await t.runAsync(() => tags.apply([a], {red.id: true}));
    await open(t, home: const TagsPage());
    await t.tap(find.byTooltip('Excluir etiqueta'));
    await t.pumpAndSettle();
    expect(find.textContaining('não é apagado'), findsOneWidget);
    await t.tap(find.text('Excluir'));
    await t.pumpAndSettle();
    expect(tags.all, isEmpty);
    expect(File(a).existsSync(), isTrue);
    await t.tap(find.text('Desfazer'));
    await t.pumpAndSettle();
    expect(tags.of(a), hasLength(1));
  });

  testWidgets('letra grande e tela estreita não estouram', (t) async {
    final red = tags.create('Um nome de etiqueta bem comprido', 0xF43F5E);
    await t.runAsync(() => tags.apply([a, b], {red.id: true}));
    await open(t, home: TagPage(red.id), scale: 2, size: const Size(320, 640));
    await disk(t);
    expect(t.takeException(), isNull);
    final context = t.element(find.byType(Scaffold).first);
    showTagSheet(context, [a, b]).ignore();
    await t.pumpAndSettle();
    await t.tap(find.text('Nova etiqueta'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
