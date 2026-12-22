import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/file_kinds.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/index_isolate.dart';
import 'package:nexa_files/core/jobs.dart';
import 'package:nexa_files/core/overview.dart';
import 'package:nexa_files/core/storage_index.dart';
import 'package:nexa_files/core/storage_index_service.dart';

// Caminhos que saíram da thread da interface (ANR): os resultados têm de ser os mesmos de antes.

StorageIndex _index() {
  final t = DateTime(2026, 12, 1).millisecondsSinceEpoch;
  DirFiles files(List<String> names, int kind) {
    final ends = Uint32List(names.length);
    var at = 0;
    for (var i = 0; i < names.length; i++) {
      ends[i] = at += names[i].length;
    }
    return DirFiles(
      names.join(),
      ends,
      Int64List.fromList([for (var i = 0; i < names.length; i++) (i + 1) * 100]),
      Int64List.fromList([for (var i = 0; i < names.length; i++) t + i * 1000]),
      Uint8List.fromList(List.filled(names.length, kind)),
    );
  }

  final dcim = IndexDir('DCIM', t, 0, files(['a.jpg', 'b.jpg', 'c.jpg'], FileKind.image.index), const []);
  final docs = IndexDir('Docs', t, 0, files(['x.pdf', 'b.txt'], FileKind.document.index), const []);
  return StorageIndex('/r', IndexDir('/r', t, 0, DirFiles.empty, [dcim, docs]), DateTime(2026, 12, 2));
}

// Consultas enviadas ao isolate: funções de nível superior, para a closure não levar o escopo do teste.
Iterable<AnalysisItem> Function(StorageIndex) _imagesOf(String root) =>
    (i) => i.filesOfKind(root, FileKind.image);

int _fileCount(StorageIndex i) => i.tree.fileCount;

Future<int> _untilCancelled(StorageIndex _, QueryContext ctx) async {
  while (!ctx.cancelled) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  return -1;
}

void main() {
  test('sortEntries keeps folders first and orders by name/type/size', () {
    FsEntry e(String name, {bool dir = false, int size = 0}) =>
        FsEntry(path: '/x/$name', isDir: dir, size: size, modified: DateTime(2026));
    final list = [e('b.txt', size: 3), e('Zeta', dir: true), e('A.pdf', size: 9), e('alpha', dir: true), e('c.mp4')];
    expect(sortEntries(list, SortBy.name).map((x) => x.name), ['alpha', 'Zeta', 'A.pdf', 'b.txt', 'c.mp4']);
    expect(sortEntries(list, SortBy.type).map((x) => x.name), ['alpha', 'Zeta', 'c.mp4', 'A.pdf', 'b.txt']);
    expect(sortEntries(list, SortBy.size, descending: true).map((x) => x.name).take(3), ['Zeta', 'alpha', 'A.pdf']);
    expect(list.first.name, 'b.txt'); // a entrada não é alterada
  });

  test('listDirectory and countItems run off the UI isolate with the same results', () async {
    final tmp = await Directory.systemTemp.createTemp('nexa_list');
    addTearDown(() => tmp.delete(recursive: true));
    File(joinPath(tmp.path, 'a.txt')).writeAsStringSync('12345');
    File(joinPath(tmp.path, '.hidden')).writeAsStringSync('x');
    Directory(joinPath(tmp.path, 'sub')).createSync();
    final shown = await listDirectory(tmp.path);
    expect(shown.map((e) => e.name).toSet(), {'a.txt', 'sub'});
    expect(shown.firstWhere((e) => e.name == 'a.txt').size, 5);
    expect(shown.firstWhere((e) => e.name == 'sub').isDir, isTrue);
    expect((await listDirectory(tmp.path, showHidden: true)).length, 3);
    expect(await countItems(tmp.path, hidden: false), 2);
    expect(await countItems(tmp.path, hidden: true), 3);
    await expectLater(listDirectory(joinPath(tmp.path, 'missing')), throwsA(isA<FileSystemException>()));
  });

  test('FileHits: só (pasta, posição) até pedir a página; ordem e totais iguais aos da lista', () {
    final idx = _index();
    final hits = idx.filesOfKind('/r', FileKind.image);
    expect(hits.length, 3);
    expect(hits.totalBytes, 600);
    expect([for (final i in hits) baseName(i.path)], ['c.jpg', 'b.jpg', 'a.jpg']); // mais novos primeiro
    expect(hits.page(1, 10).map((i) => i.path), [
      joinPath(joinPath('/r', 'DCIM'), 'b.jpg'),
      joinPath(joinPath('/r', 'DCIM'), 'a.jpg'),
    ]);
    expect(hits.page(5, 10), isEmpty);
    expect(idx.largest('/r', limit: 2).map((i) => i.size), [300, 200]);
    expect(FileHits.none, isEmpty);
  });

  test('pageOf: páginas juntas = lista inteira; a lista fica em cache até o índice mudar', () {
    final idx = _index();
    var builds = 0;
    Iterable<AnalysisItem> build(StorageIndex i) {
      builds++;
      return i.largest('/r', limit: 100);
    }

    final first = pageOf(idx, 'big', build, 0, 2);
    final second = pageOf(idx, 'big', build, 2, 2);
    final third = pageOf(idx, 'big', build, 4, 2);
    expect(builds, 1);
    expect((first.total, first.bytes), (5, 100 + 200 + 300 + 100 + 200));
    expect([...first.items, ...second.items, ...third.items].map((i) => i.path), build(idx).map((i) => i.path));
    pageOf(_index(), 'big', build, 0, 2); // outra geração: monta de novo
    expect(builds, 3);
    final plain = pageOf(idx, 'list', (_) => [AnalysisItem(path: '/r/z', size: 7)], 0, 10);
    expect((plain.total, plain.bytes, plain.items.single.path), (1, 7, '/r/z'));
  });

  test('folderPage: filhos maiores primeiro, em páginas, com o total da pasta', () {
    final idx = _index();
    final all = folderPage(idx, '/r', whole: 1000, limit: 10);
    expect(all.total, 2);
    expect(all.bytes, 900);
    expect(all.entries.map((e) => baseName(e.item.path)), ['DCIM', 'Docs']);
    expect(all.entries.first.share, .6);
    final dcim = joinPath('/r', 'DCIM');
    final p1 = folderPage(idx, dcim, whole: 0, limit: 2), p2 = folderPage(idx, dcim, whole: 0, offset: 2, limit: 2);
    expect([...p1.entries, ...p2.entries].map((e) => e.item.size), [300, 200, 100]);
    expect(folderSizes(idx, dcim, whole: 0).length, 3);
    expect(folderPage(idx, '/nada', whole: 0).total, 0);
  });

  test('isolate do índice: varre, responde consultas e páginas, totais e cancelamento', () async {
    final tmp = await Directory.systemTemp.createTemp('nexa_iso');
    addTearDown(() => tmp.delete(recursive: true));
    for (var i = 0; i < 30; i++) {
      File(joinPath(tmp.path, 'f$i.jpg')).writeAsBytesSync(List.filled(i + 1, 1));
    }
    Directory(joinPath(tmp.path, 'sub')).createSync();
    File(joinPath(joinPath(tmp.path, 'sub'), 'x.txt')).writeAsBytesSync(List.filled(1000, 1));
    final s = StorageIndexService.instance;
    final info = await s.ensureLoaded(tmp.path);
    expect(info.root, tmp.path);
    expect(info.summary.files, 31);
    expect(info.summary.kinds[FileKind.image], 465);
    expect(s.indexFor(joinPath(tmp.path, 'sub')), same(info));

    final local = scanIndexSync(tmp.path).filesOfKind(tmp.path, FileKind.image).map((i) => i.path).toList();
    final pages = <AnalysisItem>[];
    for (var o = 0; o < 30; o += 8) {
      final c = await indexPageJob(tmp.path, 'img', _imagesOf(tmp.path), o, 8, (_) {}).result;
      expect((c.total, c.bytes), (30, 465));
      pages.addAll(c.items);
    }
    expect(pages.map((i) => i.path).toSet(), local.toSet());

    final sub = joinPath(tmp.path, 'sub');
    expect(s.summaryOf(sub), isNull); // pedido ao isolate; chega avisando os ouvintes
    await Future.doWhile(() async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return s.summaryOf(sub) == null;
    });
    expect(s.summaryOf(sub)!.size, 1000);

    final slow = s.queryJob<int>(tmp.path, _untilCancelled);
    slow.cancel();
    await expectLater(slow.result, throwsA(isA<JobCancelled>()));
    expect(await s.query(tmp.path, _fileCount), 31); // o isolate segue respondendo
  });

  test('ordem natural: nota_2 antes de nota_10, com zeros e números enormes', () {
    final names = [
      'nota_10',
      'Nota_2',
      'nota_1',
      'nota_02',
      'a10b2',
      'a10b10',
      'a9',
      '9',
      '10',
      'x999999999999999999999999999999',
      'x1',
    ];
    expect(names..sort(compareNames), [
      '9',
      '10',
      'a9',
      'a10b2',
      'a10b10',
      'nota_1',
      'Nota_2',
      'nota_02',
      'nota_10',
      'x1',
      'x999999999999999999999999999999', //
    ]);
  });
}
