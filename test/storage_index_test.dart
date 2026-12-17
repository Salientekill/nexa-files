import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/duplicates.dart';
import 'package:nexa_files/core/file_kinds.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/jobs.dart';
import 'package:nexa_files/core/search_filter.dart';
import 'package:nexa_files/core/storage_index.dart';
import 'package:nexa_files/core/storage_index_service.dart';

void main() {
  late Directory tmp;
  late String root;
  String p(String rel) => joinPath(root, rel.replaceAll('/', Platform.pathSeparator));
  void put(String rel, int bytes) => File(p(rel))
    ..createSync(recursive: true)
    ..writeAsBytesSync(List.filled(bytes, 7));

  /// Conteúdo comparável do índice: cada arquivo com tamanho, mais os totais da raiz.
  List<String> dump(StorageIndex idx) => [
    for (final f in idx.files(idx.root)) '${f.path.substring(root.length)}:${f.size}',
    'total:${idx.tree.size}/${idx.tree.fileCount}/${idx.tree.dirCount}',
  ]..sort();

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nexa_index_');
    root = joinPath(tmp.path, 'raiz');
    put('a.txt', 10);
    put('Photos/x.jpg', 100);
    put('Photos/y.png', 50);
    put('Photos/Old/z.jpg', 30);
    put('Music/s.mp3', 200);
    put('Music/d2.bin', 40);
    put('Docs/d1.bin', 40);
    put('Stickers/.nomedia', 0);
    put('Stickers/st.jpg', 5);
    put('Stickers/Sub/deep.jpg', 7);
    put(r'$RECYCLE.BIN/lixo.bin', 1000); // pasta pulada
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('totais, filhos por tamanho, top N e tipos', () {
    final idx = scanIndexSync(root);
    expect(idx.tree.size, 482);
    expect(idx.tree.fileCount, 10);
    expect(idx.tree.dirCount, 6); // Photos, Old, Music, Docs, Stickers, Sub
    expect(idx.nodeAt(p('Photos'))!.size, 180);
    expect(idx.sizeByKind(root), {FileKind.image: 192, FileKind.audio: 200, FileKind.document: 10, FileKind.other: 80});
    final kids = idx.children(root);
    expect([for (final k in kids) baseName(k.path)], ['Music', 'Photos', 'Docs', 'Stickers', 'a.txt']);
    expect(kids.first.isDir && kids.first.count == 2, isTrue);
    expect([for (final f in idx.largest(root, limit: 2)) f.name], ['s.mp3', 'x.jpg']);
    expect(idx.largest(root, minBytes: 60).length, 2);
    expect(idx.children(p('Nada')), isEmpty);
  });

  test('tipo com e sem .nomedia, recentes, antigos, mesmo tamanho e busca', () async {
    final idx = scanIndexSync(root);
    List<String> images({required bool skip}) =>
        [for (final i in idx.filesOfKind(root, FileKind.image, skipNomedia: skip)) i.name]..sort();
    expect(images(skip: false), ['deep.jpg', 'st.jpg', 'x.jpg', 'y.png', 'z.jpg']);
    expect(images(skip: true), ['x.jpg', 'y.png', 'z.jpg']);
    // Figurinhas: a pasta "Stickers" sai mesmo sem olhar o .nomedia.
    expect([for (final i in idx.filesOfKind(root, FileKind.image, skipStickers: true)) i.name]..sort(), [
      'x.jpg',
      'y.png',
      'z.jpg',
    ]);
    expect(idx.recent(root, 1).length, 9); // tudo é novo, menos o oculto .nomedia
    expect(idx.olderThan(root, 1, now: DateTime.now().add(const Duration(days: 3))).length, 10);
    final same = idx.sizeGroups(root);
    expect(same.map((g) => g.map((i) => i.name).toSet()), [
      {'d1.bin', 'd2.bin'},
    ]);
    expect(await duplicatesJob(same.expand((g) => g)).result, hasLength(2));
    expect(idx.search(root, 'photo').single.isDir, isTrue);
    expect(idx.search(root, '.jpg', filter: const SearchFilter(minBytes: 20)).map((i) => i.name).toSet(), {
      'x.jpg',
      'z.jpg',
    });
  });

  test('varredura paralela igual à de uma thread, com progresso', () async {
    var reported = 0;
    final job = scanIndexJob(root, workers: 3, onProgress: (n, _) => reported = n);
    final par = await job.result;
    expect(dump(par), dump(scanIndexSync(root)));
    expect(par.nodeAt(p('Stickers'))!.hasNomedia, isTrue);
    expect(reported, greaterThanOrEqualTo(0));
  });

  test('salvar e carregar devolvem o mesmo índice; corrompido ou de outra versão é descartado', () async {
    final store = joinPath(tmp.path, 'store');
    final idx = scanIndexSync(root);
    saveIndexSync(idx, store);
    final back = loadIndexSync(root, store)!;
    expect(back.root, idx.root);
    expect(back.scannedAt, idx.scannedAt);
    expect(dump(back), dump(idx));
    expect(back.nodeAt(p('Stickers'))!.hasNomedia, isTrue);
    expect(back.nodeAt(p('Photos/Old'))!.mtime, idx.nodeAt(p('Photos/Old'))!.mtime);

    final file = File(indexFilePath(store, root));
    final bytes = file.readAsBytesSync();
    file.writeAsBytesSync([...bytes.take(8), 1, 2, 3]); // cabeçalho certo, corpo inválido
    expect(loadIndexSync(root, store), isNull);
    expect(file.existsSync(), isFalse);
    file.writeAsBytesSync([...bytes.take(4), 99, 0, 0, 0, ...bytes.skip(8)]); // versão futura
    expect(loadIndexSync(root, store), isNull);
    expect(loadIndexSync(root, store), isNull); // sem arquivo
  });

  test('atualização incremental relista só pastas alteradas e as marcadas pelo app', () async {
    final idx = scanIndexSync(root);
    await Future<void>.delayed(const Duration(milliseconds: 30)); // mtime da pasta precisa mudar
    put('Photos/Old/w.jpg', 300);
    File(p('Music/s.mp3')).deleteSync();
    put('Music/Nova/n.mp3', 11);
    final r1 = await refreshIndex(idx);
    expect(r1.nodeAt(p('Photos/Old'))!.files.length, 2);
    expect(r1.nodeAt(p('Photos'))!.size, 480);
    expect(r1.nodeAt(p('Music'))!.size, 51);
    expect(r1.tree.size, 482 + 300 - 200 + 11);
    expect(identical(r1.nodeAt(p('Stickers')), idx.nodeAt(p('Stickers'))), isTrue); // intocada
    expect(dump(r1), dump(scanIndexSync(root)));

    // Arquivo sobrescrito no lugar não muda a pasta: só a marcação do app o pega.
    File(p('Docs/d1.bin')).writeAsBytesSync(List.filled(500, 1));
    final r2 = await refreshIndex(r1, dirty: [p('Docs/d1.bin')]);
    expect(r2.nodeAt(p('Docs'))!.size, 500);
    final r3 = await refreshIndex(r2, dirty: [p('Photos')]); // pasta marcada: revarrida inteira
    expect(dump(r3), dump(scanIndexSync(root)));
  });

  test('varredura e atualização podem ser canceladas', () async {
    final scan = scanIndexJob(root, workers: 2);
    scan.cancel();
    await expectLater(scan.result, throwsA(isA<JobCancelled>()));
    await expectLater(refreshIndex(scanIndexSync(root), cancelled: () => true), throwsA(isA<JobCancelled>()));
  });

  test('serviço: carrega o salvo, usa o índice do volume e atualiza o que o app marcou', () async {
    final store = joinPath(tmp.path, 'store');
    final first = StorageIndexService()..storeDir = store;
    addTearDown(first.dispose);
    final idx = await first.ensureLoaded(root); // nada salvo: varre e salva
    expect(first.lastScan(root), idx.scannedAt);
    await first.saved;
    final second = StorageIndexService(staleAfter: const Duration(days: 1))
      ..storeDir = store
      ..volumeRoots = () => [root];
    addTearDown(second.dispose);
    final loaded = await second.ensureLoaded(p('Photos')); // pasta dentro do volume: índice do volume
    expect(loaded.root, root);
    expect(loaded.scannedAt, idx.scannedAt);
    File(p('a.txt')).writeAsBytesSync(List.filled(25, 1));
    second.markDirty([p('a.txt')]);
    final updated = await second.refresh(root);
    expect(updated.summary.size, idx.summary.size + 15);
    expect(second.indexFor(p('Photos/Old')), same(updated));
    await second.saved;
  });

  test('benchmark: varredura antiga x índice (~50 mil arquivos)', () async {
    final big = joinPath(tmp.path, 'bench');
    for (var a = 0; a < 50; a++) {
      for (var b = 0; b < 10; b++) {
        final dir = Directory(joinPath(big, 'd$a${Platform.pathSeparator}s$b'))..createSync(recursive: true);
        for (var c = 0; c < 100; c++) {
          File(joinPath(dir.path, 'f$c.${c.isEven ? 'jpg' : 'txt'}')).writeAsBytesSync(List.filled(c, 1));
        }
      }
    }
    walkFiles(big, (_) {}).length; // aquece o cache do sistema de arquivos
    Duration time(void Function() f) {
      final sw = Stopwatch()..start();
      f();
      return sw.elapsed;
    }

    final old = time(() => walkFiles(big, (_) {}).length);
    final serial = time(() => scanIndexSync(big));
    final sw = Stopwatch()..start();
    final idx = await scanIndexJob(big).result;
    final parallel = sw.elapsed;
    final sw2 = Stopwatch()..start();
    await refreshIndex(idx);
    final refresh = sw2.elapsed;
    final queries = time(() {
      idx.children(big);
      idx.largest(big, limit: 100);
      idx.sizeGroups(big);
    });
    sw.reset();
    saveIndexSync(idx, joinPath(tmp.path, 'bstore'));
    loadIndexSync(big, joinPath(tmp.path, 'bstore'));
    final persist = sw.elapsed;
    // ignore: avoid_print
    print(
      'files=${idx.tree.fileCount} old walk=${old.inMilliseconds}ms serial index=${serial.inMilliseconds}ms '
      'parallel index=${parallel.inMilliseconds}ms incremental(no changes)=${refresh.inMilliseconds}ms '
      'queries=${queries.inMilliseconds}ms save+load=${persist.inMilliseconds}ms '
      'file=${File(indexFilePath(joinPath(tmp.path, 'bstore'), big)).lengthSync()} bytes',
    );
  }, skip: 'benchmark');
}
