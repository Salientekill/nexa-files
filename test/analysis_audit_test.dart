import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/insights.dart';
import 'package:nexa_files/core/similar_images.dart';
import 'package:nexa_files/core/storage_index.dart';
import 'package:nexa_files/core/storage_index_service.dart';
import 'package:nexa_files/core/storage_report.dart';
import 'package:nexa_files/core/transfer.dart';

// Falhas achadas na auditoria da aba Análise: cada teste cobre uma que podia apagar ou esconder arquivos.
void main() {
  late Directory tmp;
  late String root;
  String p(String rel) => joinPath(root, rel.replaceAll('/', Platform.pathSeparator));
  File put(String rel, String text, {int days = 0}) {
    final f = File(p(rel))
      ..createSync(recursive: true)
      ..writeAsStringSync(text);
    if (days > 0) f.setLastModifiedSync(DateTime.now().subtract(Duration(days: days)));
    return f;
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nexa_audit_');
    root = joinPath(tmp.path, 'raiz');
    Directory(root).createSync();
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('mover dois arquivos de mesmo nome com "substituir" não perde nenhum', () async {
    for (final move in [false, true]) {
      put('a$move/foto.jpg', 'primeira');
      put('b$move/FOTO.jpg', 'segunda');
      put('d$move/foto.jpg', 'antiga');
      final t = TransferTask(
        sources: [p('a$move/foto.jpg'), p('b$move/FOTO.jpg')],
        targetDir: p('d$move'),
        move: move,
        policy: ConflictPolicy.overwrite,
      );
      await t.run();
      expect(t.errors, isEmpty);
      expect(
        {for (final f in Directory(p('d$move')).listSync()) File(f.path).readAsStringSync()},
        {'primeira', 'segunda'},
      );
    }
  });

  group('limpeza', () {
    test('pasta de cache: só o que está parado há um dia, sem repetir pastas, mesmo dentro da raiz', () {
      final old = put('cache/velho.tmp', 'x', days: 3);
      put('cache/novo.tmp', 'y');
      List<JunkGroup> junk(Duration minAge, [DateTime? now]) =>
          findJunk(root, [p('cache'), p('cache')], (_) {}, minCacheAge: minAge, now: now);
      List<String> cache(List<JunkGroup> g) => [
        for (final x in g)
          if (x.kind == JunkKind.cache)
            for (final i in x.items) i.name,
      ];
      // Data de modificação antiga num arquivo criado agora (instalador extraindo): ainda está em uso.
      expect(old.existsSync(), isTrue);
      expect(cache(junk(const Duration(days: 1))), isEmpty);
      final later = DateTime.now().add(const Duration(days: 2));
      expect(cache(junk(const Duration(days: 1), later))..sort(), ['novo.tmp', 'velho.tmp']);
      expect(cache(junk(Duration.zero))..sort(), ['novo.tmp', 'velho.tmp']);
      expect(junk(Duration.zero).any((g) => g.kind == JunkKind.loose), isFalse, reason: 'contado duas vezes');
    });

    test('downloads que ainda podem ser retomados, .chk e miniaturas de outros apps ficam de fora', () {
      put('Download/$partialDownloadsDir/k/filme.mkv', 'x', days: 3);
      put('Download/$partialDownloadsDir/z/filme.mkv', 'x', days: 9);
      put('jogo/save.chk', 'x');
      put('Android/media/app/.thumbnails/t.jpg', 'x');
      put('DCIM/.thumbnails/t.jpg', 'x');
      final items = [for (final g in findJunk(root, const [], (_) {})) ...g.items.map((i) => i.path)];
      expect(items.toSet(), {p('Download/$partialDownloadsDir/z/filme.mkv'), p('DCIM/.thumbnails/t.jpg')});
    });

    test('o resultado guardado não mostra o que já foi apagado', () async {
      put('a.log', '1');
      put('b.log', '2');
      final idx = scanIndexSync(root);
      computeInsights(idx, root);
      File(p('a.log')).deleteSync();
      expect([for (final g in cachedJunk(idx, root)!) ...g.items.map((i) => i.name)], ['b.log']);
    });

    test('só miniaturas e cache são apagados de vez; o resto vai para a lixeira', () {
      expect(
        {
          for (final k in JunkKind.values)
            if (k.disposable) k,
        },
        {JunkKind.thumbs, JunkKind.cache},
      );
    });
  });

  group('cópias', () {
    final items = [
      const AnalysisItem(path: '/s/a', size: 1, group: 1),
      const AnalysisItem(path: '/s/b', size: 1, group: 1),
      const AnalysisItem(path: '/s/c', size: 1, group: 2),
      const AnalysisItem(path: '/s/d', size: 1, group: 2),
    ];
    test('avisa quando a seleção leva todas as cópias de um grupo', () {
      expect(groupsWithoutSurvivor(items, {'/s/b', '/s/d'}), 0);
      expect(groupsWithoutSurvivor(items, {'/s/a', '/s/b', '/s/d'}), 1);
    });

    test('arquivo que o Android já vai apagar não vale como cópia', () {
      expect(isPendingOrTrashed('/s/DCIM/.trashed-1790000000-foto.jpg'), isTrue);
      expect(isPendingOrTrashed('/s/DCIM/.pending-1790000000-foto.jpg'), isTrue);
      expect(isPendingOrTrashed('/s/DCIM/foto.jpg'), isFalse);
    });

    test('fotos parecidas: todas do grupo se parecem com a primeira, sem corrente', () {
      expect(groupSimilar([0x0, 0x3, 0xF, 0x3F], maxDistance: 2), [
        [0, 1],
        [2, 3],
      ]);
    });
  });

  test('arquivos grandes: sem dados de jogos, repositórios e sistema, mas com os do WhatsApp', () {
    void big(String rel) => (File(p(rel))..createSync(recursive: true)).openSync(mode: FileMode.write)
      ..truncateSync(largeFileBytes)
      ..closeSync();
    big('Android/obb/jogo/main.obb');
    big('Android/data/app/x.bin');
    big('projeto/.git/pack.bin');
    big('Windows/memory.dmp');
    big('Android/media/com.whatsapp/v.mp4');
    big('Movies/f.mp4');
    final idx = scanIndexSync(root);
    expect({for (final i in largeFiles(idx, root)) i.name}, {'v.mp4', 'f.mp4'});
    expect({for (final i in largeVideos(idx.nodeAt(root)!, root)) i.name}, {'v.mp4', 'f.mp4'});
  });

  test('redundantes: cópias de segurança ficam de fora e o que deixou de estar vazio não é apagado', () {
    put('a.bak', 'x');
    put('b.old', 'x');
    put('c.tmp', 'x');
    put('baixando.crdownload', 'x');
    put('parado.crdownload', 'x', days: 9);
    put('vazio.txt', '');
    Directory(p('Vazia')).createSync();
    final found = redundantFiles(scanIndexSync(root), root);
    expect({for (final i in found) i.name}, {'c.tmp', 'parado.crdownload', 'vazio.txt', 'Vazia'});
    expect(found.where(stillRedundant), hasLength(4));
    put('Vazia/novo.txt', 'x');
    put('vazio.txt', 'agora tem conteúdo');
    expect({for (final i in found.where(stillRedundant)) i.name}, {'c.tmp', 'parado.crdownload'});
  });

  group('índice', () {
    test('arquivo que cresce no lugar aparece na atualização rápida', () async {
      final f = put('logs/a.txt', 'curto');
      final idx = scanIndexSync(root);
      f.writeAsStringSync('bem mais comprido');
      expect((await refreshIndex(idx)).tree.size, 'bem mais comprido'.length);
    });

    test('nada mudou: devolve o mesmo índice', () async {
      put('a/b/c.txt', 'x');
      final idx = scanIndexSync(root);
      expect(await refreshIndex(idx), same(idx));
    });

    StorageIndexService service() {
      final s = StorageIndexService(staleAfter: const Duration(days: 1))..storeDir = joinPath(tmp.path, 'store');
      addTearDown(s.dispose);
      return s;
    }

    test('nada mudou: a geração é a mesma e a hora da análise avança', () async {
      put('a.txt', 'x');
      final s = service();
      final info = await s.ensureLoaded(root);
      final at = info.scannedAt;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await s.refresh(root), same(info));
      expect(info.scannedAt.isAfter(at), isTrue);
      await s.saved;
    });

    test('"analisar tudo" durante uma atualização roda depois dela', () async {
      put('velho/a.txt', 'x', days: 30);
      final s = service();
      await s.ensureLoaded(root);
      File(p('velho/a.txt'))
        ..writeAsStringSync('cresceu no lugar')
        ..setLastModifiedSync(DateTime.now().subtract(const Duration(days: 20)));
      final quick = s.refresh(root), full = s.fullRescan(root);
      await quick;
      expect((await full).summary.size, 'cresceu no lugar'.length);
      await s.saved;
    });

    test('se o isolate do índice cair, a próxima consulta o recria', () async {
      put('a.txt', 'abc');
      final s = service();
      await s.ensureLoaded(root);
      await s.saved;
      await expectLater(s.queryJob<int>(root, _die).result, throwsA(anything));
      expect(await s.query(root, _size), 3);
      await s.saved;
    });
  });

  test('ordenar por tamanho, data e nome, igual em páginas e em listas prontas', () {
    put('b.txt', '22', days: 1);
    put('A.txt', '333', days: 3);
    put('c.txt', '1', days: 2);
    final idx = scanIndexSync(root);
    for (final (sort, names) in const [
      (ItemSort.largest, ['A.txt', 'b.txt', 'c.txt']),
      (ItemSort.smallest, ['c.txt', 'b.txt', 'A.txt']),
      (ItemSort.newest, ['b.txt', 'c.txt', 'A.txt']),
      (ItemSort.oldest, ['A.txt', 'c.txt', 'b.txt']),
      (ItemSort.name, ['A.txt', 'b.txt', 'c.txt']),
    ]) {
      expect([for (final i in idx.largest(root).sorted(sort)) i.name], names);
      expect([for (final i in sortItems(idx.files(root), sort)) i.name], names);
    }
  });
}

int _die(StorageIndex _, QueryContext _) => Isolate.exit();
int _size(StorageIndex i) => i.tree.size;
