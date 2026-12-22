import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/content_hash.dart';
import 'package:nexa_files/core/duplicates.dart';
import 'package:nexa_files/core/file_memo.dart';
import 'package:nexa_files/core/jobs.dart';
import 'package:nexa_files/core/similar_images.dart';
import 'package:nexa_files/l10n/app_localizations.dart';
import 'package:nexa_files/ui/analysis/items_page.dart';
import 'package:nexa_files/ui/analysis/stage_view.dart';
import 'package:nexa_files/ui/widgets/common.dart';
import 'package:nexa_files/ui/widgets/line_icon.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('nexa_speed'));
  tearDown(() => dir.delete(recursive: true));

  AnalysisItem write(String name, List<int> bytes) {
    final f = File('${dir.path}/$name')..writeAsBytesSync(bytes);
    return AnalysisItem(path: f.path, size: bytes.length, modified: f.lastModifiedSync());
  }

  Uint8List random(int n, [int seed = 1]) {
    final r = Random(seed);
    return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
  }

  group('hash do conteúdo', () {
    test('um byte diferente em qualquer lugar muda o resultado, em qualquer tamanho', () {
      for (final n in [1, 31, 32, 33, 40000, (1 << 20) - 1, 1 << 20, (1 << 20) + 5]) {
        final bytes = random(n), base = fullHash(write('a', bytes).path, n);
        expect(fullHash(write('b', bytes).path, n), base);
        for (final at in {0, n ~/ 2, n - 1}) {
          final other = Uint8List.fromList(bytes)..[at] ^= 1;
          expect(fullHash(write('b', other).path, n), isNot(base), reason: '$n bytes, posição $at');
        }
      }
    });

    test('sameBytes só aceita arquivos idênticos', () {
      for (final n in [1, 7, 8, 9, (1 << 20) + 3]) {
        final bytes = random(n), a = write('a', bytes).path;
        expect(sameBytes(a, write('b', bytes).path), isTrue);
        for (final at in {0, n ~/ 2, n - 1}) {
          expect(sameBytes(a, write('b', Uint8List.fromList(bytes)..[at] ^= 1).path), isFalse, reason: '$n, $at');
        }
        expect(sameBytes(a, write('b', [...bytes, 0]).path), isFalse);
      }
      expect(sameBytes('${dir.path}/a', '${dir.path}/nada'), isFalse);
      expect(sameBytes('${dir.path}/a', '${dir.path}/a'), isFalse, reason: 'é o próprio arquivo, não uma cópia');
    });

    test('arquivo cortado é erro, não um hash errado', () {
      final f = write('a', random(1000));
      expect(() => fullHash(f.path, 2000), throwsA(isA<FileSystemException>()));
    });
  });

  group('duplicados', () {
    test('iguais no começo e no fim mas diferentes no meio não são cópias', () async {
      final bytes = random(300000), other = Uint8List.fromList(bytes)..[150000] ^= 1;
      final items = [write('a', bytes), write('b', other), write('c', bytes)];
      final dupes = await duplicatesJob(items).result;
      expect({for (final d in dupes) d.name}, {'a', 'c'});
    });

    test('o andamento nunca volta para trás e termina em 100%', () async {
      final items = [
        for (var i = 0; i < 60; i++) write('p$i', random(500, i ~/ 2)),
        for (var i = 0; i < 12; i++) write('g$i', random(90000, i ~/ 3)),
      ];
      final seen = <StageProgress>[];
      final dupes = await duplicatesJob(items, onStage: seen.add).result;
      expect(dupes, hasLength(72));
      final values = seen.map(overallProgress).toList();
      for (var i = 1; i < values.length; i++) {
        expect(values[i], greaterThanOrEqualTo(values[i - 1]));
      }
      expect(values.last, 1);
      expect({for (final p in seen) p.stage}, {1, 2});
    });

    test('cancelar guarda o que já foi lido', () async {
      final items = [for (var i = 0; i < 400; i++) write('p$i', random(3000, i ~/ 2))];
      late final Job<List<AnalysisItem>> job;
      job = duplicatesJob(items, memoDir: dir.path, onStage: (p) => p.done == 100 ? job.cancel() : null);
      await expectLater(job.result, throwsA(isA<JobCancelled>()));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final memo = FileMemo.open(dir.path, 'duplicates');
      expect(items.where((i) => memo.entry(i.path, kind: 'pontas') != null).length, greaterThanOrEqualTo(99));
      expect(await duplicatesJob(items, memoDir: dir.path).result, hasLength(400));
    });
  });

  test('memória: 100 mil resultados continuam lá, e uma linha cortada não estraga as outras', () {
    final when = DateTime(2026);
    final memo = FileMemo.open(dir.path, 't');
    for (var i = 0; i < 100000; i++) {
      memo.put('/x/$i', 'h$i', size: i, modified: when);
    }
    memo.save();
    File('${dir.path}/memo_t.jsonl').writeAsStringSync('["/x/5|",5,', mode: FileMode.append);
    FileMemo.open(dir.path, 't')
      ..put('/x/novo', 'n', size: 1, modified: when)
      ..save();
    final again = FileMemo.open(dir.path, 't');
    expect(again.entry('/x/0')?.$3, 'h0');
    expect(again.entry('/x/99999')?.$3, 'h99999');
    expect(again.entry('/x/novo')?.$3, 'n');
  });

  group('fotos semelhantes', () {
    test('o agrupamento por faixas acha os mesmos pares que comparar todas com todas', () {
      final r = Random(7);
      int word() => (r.nextInt(1 << 32) << 32) | r.nextInt(1 << 32);
      final hashes = <int>[];
      for (var i = 0; i < 120; i++) {
        final base = word();
        hashes.add(base);
        for (var k = r.nextInt(4); k > 0; k--) {
          var near = base;
          for (var b = r.nextInt(9); b > 0; b--) {
            near ^= 1 << r.nextInt(64);
          }
          hashes.add(near);
        }
      }
      hashes.shuffle(r);
      // Referência: componentes ligados, por força bruta.
      final label = List.generate(hashes.length, (i) => i);
      for (var changed = true; changed;) {
        changed = false;
        for (var i = 0; i < hashes.length; i++) {
          for (var j = 0; j < hashes.length; j++) {
            if (label[j] < label[i] && hammingDistance(hashes[i], hashes[j]) <= similarMaxDistance) {
              label[i] = label[j];
              changed = true;
            }
          }
        }
      }
      final components = <int, List<int>>{};
      for (var i = 0; i < label.length; i++) {
        (components[label[i]] ??= []).add(i);
      }
      // Em cada componente, só fica junto quem se parece com o primeiro; o resto forma outros grupos.
      final expected = <String>{};
      for (var left in components.values) {
        while (left.length > 1) {
          bool near(int i) => hammingDistance(hashes[left.first], hashes[i]) <= similarMaxDistance;
          final group = left.where(near).toList();
          if (group.length > 1) expected.add(group.join(','));
          left = left.where((i) => !group.contains(i)).toList();
        }
      }
      expect({for (final g in groupSimilar(hashes)) (g.toList()..sort()).join(',')}, expected);
    });

    test('abre os arquivos de verdade, junta as parecidas e na segunda vez não abre de novo', () async {
      img.Image scene(int seed, {int light = 0}) {
        final r = Random(seed), im = img.Image(width: 320, height: 240);
        for (var k = 0; k < 14; k++) {
          final c = img.ColorRgb8(r.nextInt(200) + light, r.nextInt(200) + light, r.nextInt(200) + light);
          final x = r.nextInt(300), y = r.nextInt(220);
          img.fillRect(im, x1: x, y1: y, x2: x + 80, y2: y + 60, color: c);
        }
        return im;
      }

      final items = [
        write('a.jpg', img.encodeJpg(scene(1), quality: 95)),
        write('b.png', img.encodePng(scene(1, light: 8))),
        write('c.jpg', img.encodeJpg(scene(2))),
        write('quebrada.jpg', random(2000)),
        write('enorme.jpg', img.encodePng(img.Image(width: 8000, height: 6000))), // PNG com nome de JPEG
      ];
      Future<Set<String>> run() async => {
        for (final i in await similarImagesJob(Job.wrap(Future.value(items)), memoDir: dir.path).result) i.name,
      };
      expect(await run(), {'a.jpg', 'b.png'});
      final memo = FileMemo.open(dir.path, 'similar');
      expect([
        for (final i in items) memo.entry(i.path) != null,
      ], everyElement(isTrue)); // as que não abrem também ficam anotadas
      expect(await run(), {'a.jpg', 'b.png'});
    });
  });

  Widget app(Widget home) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  testWidgets('arrastar o polegar leva ao fim de uma lista de 20 mil itens', (tester) async {
    final items = [for (var i = 0; i < 20000; i++) AnalysisItem(path: '/x/$i.txt', size: 10)];
    await tester.pumpWidget(app(ItemsPage.list('/x', 'Lista', '', items)));
    await tester.pumpAndSettle();
    expect(find.text('0.txt'), findsOneWidget);
    final list = tester.getRect(find.byType(ListView));
    final watch = Stopwatch()..start();
    await tester.timedDragFrom(
      Offset(list.right - 2, list.top + 8),
      Offset(0, list.height * 2),
      const Duration(milliseconds: 400),
    );
    await tester.pumpAndSettle();
    expect(find.text('19999.txt'), findsOneWidget);
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('senha: o olho mostra e esconde', (tester) async {
    await tester.pumpWidget(
      app(
        Scaffold(
          body: PasswordField(
            controller: TextEditingController(text: 'abc'),
            label: 'Senha',
          ),
        ),
      ),
    );
    bool hidden() => tester.widget<TextField>(find.byType(TextField)).obscureText;
    expect(hidden(), isTrue);
    await tester.tap(find.byWidgetPredicate((w) => w is LineIcon && w.icon == Icons.visibility_rounded));
    await tester.pump();
    expect(hidden(), isFalse);
  });
}
