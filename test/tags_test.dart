import 'dart:io';

import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/platform_bridge.dart';
import 'package:nexa_files/core/search_filter.dart';
import 'package:nexa_files/core/tags.dart';
import 'package:nexa_files/core/trash.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tags = Tags.instance;
  late Directory dir;
  String at(String p) => [dir.path, ...p.split('/')].join(Platform.pathSeparator);
  String file(String p, [String text = 'x']) {
    final f = File(at(p))
      ..createSync(recursive: true)
      ..writeAsStringSync(text);
    return f.path;
  }

  setUp(() {
    tags.reset();
    dir = Directory.systemTemp.createTempSync('nexa_tags');
  });
  tearDown(() {
    tags.reset();
    dir.deleteSync(recursive: true);
  });

  Future<Set<String>?> check({List<String> trashed = const [], Map<String, List<String>> found = const {}}) =>
      tags.check(
        mounted: [dir.path],
        trashed: () async => trashed.toSet(),
        find: (lost) async => {
          for (final e in found.entries)
            if (lost.containsKey(e.key)) e.key: e.value,
        },
      );

  test('marca vários, só mexe no que foi tocado e um item pode ter várias', () async {
    final a = file('a.txt'), b = file('b.txt');
    final red = tags.create(' Importante ', 0xF43F5E), blue = tags.create('Trabalho', 0x3B82F6);
    expect(red.name, 'Importante');
    await tags.apply([a], {red.id: true});
    await tags.apply([a, b], {blue.id: true});
    expect(tags.of(a), [red, blue]);
    expect(tags.of(b), [blue]);
    expect([tags.count(red.id), tags.count(blue.id)], [1, 2]);
    await tags.apply([a, b], {blue.id: false});
    expect(tags.of(a), [red]);
    expect(tags.items.keys, [a], reason: 'sem etiqueta nenhuma, sai da lista');
  });

  test('nome vazio ou repetido não serve, e a própria etiqueta pode manter o nome', () {
    final t = tags.create('Casa', 0);
    expect(tags.problem('  '), isNotNull);
    expect(tags.problem('CASA'), isNotNull);
    expect(tags.problem('casa', except: t.id), isNull);
  });

  test('excluir e desfazer devolve os itens e não apaga o que mudou no meio', () async {
    final a = file('a.txt'), b = file('b.txt');
    final x = tags.create('X', 1), y = tags.create('Y', 2);
    await tags.apply([a], {x.id: true, y.id: true});
    await tags.apply([b], {y.id: true});
    final undo = tags.remove(y.id);
    expect(tags.of(a), [x]);
    expect(tags.items.keys, [a]);
    final z = tags.create('Z', 3);
    expect(z.id, isNot(y.id), reason: 'o número da excluída não pode voltar');
    await tags.apply([b], {z.id: true});
    undo();
    expect(tags.all, [x, y, z].map((t) => tags.byId(t.id)));
    expect(tags.of(b).map((t) => t.name), ['Y', 'Z']);
    expect(tags.of(a).map((t) => t.name), ['X', 'Y']);
    undo();
    expect(tags.all.length, 3, reason: 'desfazer duas vezes não duplica');
  });

  test('segue o que o Nexa move ou renomeia, inclusive a pasta de cima; a cópia nasce sem etiqueta', () async {
    final t = tags.create('T', 1);
    final a = file('docs/a.txt');
    await tags.apply([a], {t.id: true});
    AppState.instance.pathsMoved({at('docs'): at('papeis')});
    expect(tags.of(at('papeis/a.txt')), [t]);
    expect(tags.of(a), isEmpty);
    expect(tags.of(at('papeis/a (1).txt')), isEmpty);
  });

  test('lixeira: some da contagem, volta com a etiqueta e, com outro nome, ela vai junto', () async {
    final trash = Trash([StorageVolume(path: dir.path, label: 'x', total: 0, free: 0)]);
    final t = tags.create('T', 1), a = file('docs/a.txt');
    await tags.apply([a], {t.id: true});
    final whole = await trash.moveToTrash(at('docs'));
    expect(tags.count(t.id), 0, reason: 'a pasta de cima foi para a lixeira');
    await trash.restore(whole);
    expect(tags.count(t.id), 1);

    final item = await trash.moveToTrash(a);
    file('docs/a.txt', 'outro');
    final back = await trash.restore(item);
    expect(back, isNot(a));
    expect(tags.of(back), [t]);
    expect(tags.of(a), isEmpty, reason: 'o arquivo novo de mesmo nome não herda');

    await trash.deleteForever(await trash.moveToTrash(back));
    expect(tags.items, isEmpty);
  });

  test('excluído de vez: um arquivo novo no mesmo lugar não herda a etiqueta', () async {
    final t = tags.create('T', 1), a = file('p/a.txt'), b = file('p2/b.txt');
    await tags.apply([a, b], {t.id: true});
    tags.forget([at('p')]);
    expect(tags.items.keys, [b]);
  });

  group('mudado de lugar por outro app', () {
    late Tag t;
    late String old, now;
    setUp(() async {
      t = tags.create('T', 1);
      old = file('a/foto.jpg');
      await tags.apply([old], {t.id: true});
      now = at('b/foto.jpg');
      Directory(at('b')).createSync();
      File(old).renameSync(now);
    });

    test('religa quando só um combina', () async {
      await check(
        found: {
          old: [now],
        },
      );
      expect(tags.of(now), [t]);
      expect(tags.count(t.id), 1);
    });
    test('diz o que continua perdido, para o índice ser atualizado', () async {
      expect(await check(), {old});
      expect(
        await check(
          found: {
            old: [now],
          },
        ),
        isEmpty,
      );
    });
    test('na dúvida entre dois, não religa e guarda a etiqueta', () async {
      await check(
        found: {
          old: [now, file('c/foto.jpg')],
        },
      );
      expect(tags.items.keys, [old]);
      expect(tags.count(t.id), 0);
      File(now).renameSync(old);
      await check();
      expect(tags.count(t.id), 1, reason: 'voltou para o lugar');
    });
    test('o que está na lixeira espera por ela', () async {
      await check(
        found: {
          old: [now],
        },
        trashed: [at('a')],
      );
      expect(tags.items.keys, [old]);
    });
    test('num cartão que foi tirado não procura', () async {
      var asked = false;
      await tags.check(
        mounted: [at('outro')],
        trashed: () async => const {},
        find: (_) async {
          asked = true;
          return const {};
        },
      );
      expect(asked, isFalse);
      expect(tags.items.keys, [old]);
    });
    test('não toma o lugar de um que já tem etiqueta', () async {
      final u = tags.create('U', 2);
      await tags.apply([now], {u.id: true});
      await check(
        found: {
          old: [now],
        },
      );
      expect(tags.of(now), [u]);
    });
  });

  test('a lista traz pastas antes, pula o que sumiu e aprende tamanho e data novos', () async {
    final t = tags.create('T', 1), b = file('b.txt'), gone = file('c.txt');
    Directory(at('zz')).createSync();
    await tags.apply([b, gone, at('zz')], {t.id: true});
    File(gone).deleteSync();
    File(b).writeAsStringSync('bem maior');
    final list = await tags.list(t.id);
    expect(list.map((i) => baseName(i.path)), ['zz', 'b.txt']);
    expect(tags.items[b]!.size, 9);
    expect(tags.count(t.id), 2);
  });

  test('backup: ida e volta, com backup antigo e com arquivo estragado', () async {
    final app = AppState.instance;
    final t = tags.create('Viagem', 0x14B8A6), a = file('a.txt');
    await tags.apply([a], {t.id: true});
    final text = app.exportJson();
    tags.reset();
    app.importJson(text);
    expect(tags.of(a).single.name, 'Viagem');
    expect(tags.items[a]!.size, 1);
    app.importJson('{"nexaSettings": 1}');
    expect(tags.all, hasLength(1), reason: 'backup de antes das etiquetas não apaga nada');
    tags.restore({'tags': 'x'});
    expect(tags.all, hasLength(1));
    tags.restore({
      'tags': [
        {'id': 1, 'n': 'A', 'c': 1},
      ],
      'items': {
        '/x': {
          't': [1, 99],
        },
        '/y': {
          't': [99],
        },
      },
    });
    expect(tags.items['/x']!.tags, [1], reason: 'etiqueta que não existe fica de fora');
    expect(tags.items.keys, ['/x']);
  });

  test('na busca, a etiqueta combina com os outros filtros e aceita pastas', () {
    final now = DateTime(2026, 12, 23);
    bool ok(SearchFilter f, String p, {bool isDir = false}) =>
        f.matches(path: p, isDir: isDir, size: 10, modified: now, now: now);
    const f = SearchFilter(tag: 1, tagged: {'/a/x.pdf', '/a/pasta'});
    expect(f.isEmpty, isFalse);
    expect([ok(f, '/a/x.pdf'), ok(f, '/a/y.pdf'), ok(f, '/a/pasta', isDir: true)], [true, false, true]);
    expect(ok(f.copyWith(minBytes: () => 11), '/a/x.pdf'), isFalse);
    final off = f.copyWith(tag: () => null);
    expect([off.isEmpty, off.tagged], [true, null]);
  });
}
