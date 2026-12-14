import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/duplicates.dart';
import 'package:nexa_files/core/file_memo.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('nexa_memo'));
  tearDown(() => dir.delete(recursive: true));

  test('guarda entre aberturas e só recalcula o arquivo que mudou', () {
    final f = File('${dir.path}/a.bin')..writeAsStringSync('um');
    var runs = 0;
    String read() {
      runs++;
      return f.readAsStringSync();
    }

    final memo = FileMemo.open(dir.path, 't');
    expect(memo.of(f.path, read), 'um');
    expect(memo.of(f.path, read), 'um');
    memo.save();
    expect(FileMemo.open(dir.path, 't').of(f.path, read), 'um');
    expect(runs, 1);

    f
      ..writeAsStringSync('dois')
      ..setLastModifiedSync(DateTime(2020));
    expect(FileMemo.open(dir.path, 't').of(f.path, read), 'dois');
    expect(runs, 2);
  });

  test('cache danificado começa vazio', () {
    File('${dir.path}/memo_t.jsonl').writeAsStringSync('{lixo');
    final f = File('${dir.path}/a.bin')..writeAsStringSync('um');
    expect(FileMemo.open(dir.path, 't').of(f.path, () => 'novo'), 'novo');
  });

  test('duplicados: uma cópia que mudou deixa de ser cópia, mesmo com cache e índice antigos', () async {
    final data = List.filled(200000, 7);
    final a = File('${dir.path}/a.bin')..writeAsBytesSync(data);
    final b = File('${dir.path}/b.bin')..writeAsBytesSync(data);
    final items = [
      for (final f in [a, b]) AnalysisItem(path: f.path, size: 200000, modified: f.lastModifiedSync()),
    ];
    expect(await duplicatesJob(items, memoDir: dir.path).result, hasLength(2));
    expect(await duplicatesJob(items, memoDir: dir.path).result, hasLength(2));
    b
      ..writeAsBytesSync([...data.take(199999), 8])
      ..setLastModifiedSync(DateTime(2021));
    expect(await duplicatesJob(items, memoDir: dir.path).result, isEmpty);
  });
}
