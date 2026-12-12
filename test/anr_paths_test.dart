import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/file_kinds.dart';
import 'package:nexa_files/core/fs.dart';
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

void main() {
  test('queryIndex runs the query in an isolate with the same result as on the main isolate', () async {
    final idx = _index();
    final local = idx.filesOfKind('/r', FileKind.image).map((i) => i.path).toList();
    final remote = await queryIndex(idx, (i) => i.filesOfKind('/r', FileKind.image));
    expect(remote.map((i) => i.path).toList(), local);
    expect(local, hasLength(3));
    final found = await queryIndex(idx, (i) => i.search('/r', 'b.'));
    expect(found.map((i) => baseName(i.path)).toSet(), {'b.jpg', 'b.txt'});
  });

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
}
