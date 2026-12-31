import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/job_builders.dart';
import 'package:nexa_files/core/merge_dir.dart';
import 'package:nexa_files/core/platform_bridge.dart';
import 'package:nexa_files/core/trash.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/widgets/line_icon.dart';
import 'package:nexa_files/ui/widgets/run_each.dart';
import 'package:nexa_files/ui/widgets/work_cards.dart';

Finder findLineIcon(IconData icon) => find.byWidgetPredicate((w) => w is LineIcon && w.icon == icon);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late Trash trash;
  String p(String rel) => rel.split('/').fold(tmp.path, joinPath);
  void write(String rel, String text) => File(p(rel))
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
  String read(String rel) => File(p(rel)).readAsStringSync();

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('lixeira');
    trash = Trash([StorageVolume(path: tmp.path, label: 't', total: 0, free: 0)], home: tmp.path);
  });
  tearDown(() async {
    await Trash.settled;
    tmp.deleteSync(recursive: true);
  });

  test('a pasta que o app recriou recebe de volta o que era dela, sem perder nem trocar nada', () async {
    write('Stickers/igual.webp', 'a');
    write('Stickers/mudou.webp', 'antiga');
    write('Stickers/so_na_lixeira.webp', 'b');
    write('Stickers/sub/x.webp', 'x');
    write('Stickers/outra/y.webp', 'y');
    final item = await trash.moveToTrash(p('Stickers'));
    expect(Directory(p('Stickers')).existsSync(), isFalse);
    // O WhatsApp cria a pasta de novo e já recebe coisas.
    write('Stickers/igual.webp', 'a');
    write('Stickers/mudou.webp', 'nova');
    write('Stickers/chegou.webp', 'c');
    write('Stickers/sub/z.webp', 'z');

    expect(await trash.merges(item), isTrue);
    var seen = 0;
    expect(await trash.restore(item, onProgress: (n) => seen = n), p('Stickers'));
    expect(seen, greaterThanOrEqualTo(0));
    expect(read('Stickers/igual.webp'), 'a');
    expect(File(p('Stickers/igual (1).webp')).existsSync(), isFalse);
    expect(read('Stickers/mudou.webp'), 'nova');
    expect(read('Stickers/mudou (1).webp'), 'antiga');
    expect(read('Stickers/so_na_lixeira.webp'), 'b');
    expect(read('Stickers/chegou.webp'), 'c');
    expect([read('Stickers/sub/x.webp'), read('Stickers/sub/z.webp'), read('Stickers/outra/y.webp')], ['x', 'z', 'y']);
    expect(Directory(p('Stickers (1)')).existsSync(), isFalse);
    expect(await trash.list(), isEmpty);
    expect(Directory(item.storedPath).existsSync(), isFalse);
  });

  test('pasta e arquivo com o mesmo nome ficam lado a lado', () {
    write('de/nome/a.txt', '1');
    write('de/b.txt', '2');
    write('para/nome', 'arquivo');
    write('para/b.txt/dentro', 'x');
    expect(mergeDir(p('de'), p('para')), 0);
    expect(read('para/nome (1)/a.txt'), '1');
    expect(read('para/b (1).txt'), '2');
    expect(read('para/nome'), 'arquivo');
  });

  test('apagar de vez leva tudo de dentro', () async {
    write('p/a/b/1.txt', '1');
    write('p/2.txt', '2');
    write('fora.txt', 'x');
    expect(await deleteDirJob(p('p'), (_) {}).result, isNull);
    expect(Directory(p('p')).existsSync(), isFalse);
    expect(read('fora.txt'), 'x');
    expect(await deleteDirJob(p('nada'), (_) {}).result, isA<FileSystemException>());
  });

  test('o tamanho da pasta aparece depois, sem segurar a exclusão', () async {
    write('pasta/a.txt', '12345');
    final item = await trash.moveToTrash(p('pasta'));
    expect((item.sized, item.size), (false, 0));
    await Trash.settled;
    final again = (await trash.list()).single;
    expect((again.sized, again.size), (true, 5));
  });

  testWidgets('andamento: título certo, contagem do passo e cancelar', (tester) async {
    late BuildContext context;
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (_, child) => WorkCards(child: child!),
        home: Builder(
          builder: (c) {
            context = c;
            return Scaffold(
              body: TextButton(onPressed: () => taps++, child: const Text('outra coisa')),
            );
          },
        ),
      ),
    );
    final gate = Completer<bool>();
    var stopped = false;
    final run = runEach(context, 'Movendo para a lixeira…', [1], (_, now) {
      now
        ..onCancel = (() {
          stopped = true;
          gate.complete(false);
        })
        ..tell('12 itens de volta');
      return gate.future;
    });
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Movendo para a lixeira…'), findsOneWidget);
    expect(find.text('12 itens de volta'), findsOneWidget);
    await tester.tap(find.text('outra coisa')); // o app continua livre
    expect(taps, 1);
    await tester.tap(findLineIcon(Icons.expand_more_rounded));
    await tester.pump();
    expect(find.text('Movendo para a lixeira…'), findsNothing);
    await tester.tap(findLineIcon(Icons.delete_outline_rounded));
    await tester.pump();
    await tester.tap(findLineIcon(Icons.close_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(stopped, isTrue);
    expect((await run).done, isEmpty);
    expect(find.text('Movendo para a lixeira…'), findsNothing);
  });
}
