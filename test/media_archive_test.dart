import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nexa_files/core/albums.dart';
import 'package:nexa_files/core/archive_ops.dart';
import 'package:nexa_files/core/file_kinds.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/image_rotate.dart';
import 'package:nexa_files/core/storage_index.dart';
import 'package:nexa_files/ui/editors/video_editor_page.dart' show outsideSpans;
import 'package:nexa_files/ui/viewers/zip_viewer.dart' show parentInArchive;

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('nexa_media_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  void put(String rel, {DateTime? at}) {
    final f = File(joinPath(tmp.path, rel.replaceAll('/', Platform.pathSeparator)))
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    if (at != null) f.setLastModifiedSync(at);
  }

  test('albumsOf groups images by folder with newest cover, skipping .nomedia', () {
    put('DCIM/a.jpg', at: DateTime(2024));
    put('DCIM/b.jpg', at: DateTime(2025));
    put('DCIM/v.mp4');
    put('Pics/Old/c.png', at: DateTime(2020));
    put('Stickers/.nomedia');
    put('Stickers/s.jpg');
    final idx = scanIndexSync(tmp.path);
    final albums = albumsOf(idx, tmp.path, FileKind.image, skipNomedia: true);
    expect(albums.map((a) => baseName(a.path)), ['DCIM', 'Old']);
    expect(albums.first.count, 2);
    expect(baseName(albums.first.cover), 'b.jpg');
    expect(albumsOf(idx, tmp.path, FileKind.image).length, 3);
    final items = albumItems(idx, joinPath(tmp.path, 'DCIM'), FileKind.image);
    expect(items.map((i) => baseName(i.path)), ['b.jpg', 'a.jpg']);
  });

  test('archiveChildren lists one level, including implicit folders', () {
    const entries = [
      ZipEntryInfo('a/', 0, true),
      ZipEntryInfo('a/x.txt', 5, false),
      ZipEntryInfo('a/b/y.txt', 7, false),
      ZipEntryInfo('z/w.txt', 1, false), // pasta sem entrada própria
      ZipEntryInfo('root.txt', 2, false),
    ];
    expect(archiveChildren(entries, '').map((e) => '${e.name}:${e.isDir}'), ['a:true', 'z:true', 'root.txt:false']);
    expect(archiveChildren(entries, 'a').map((e) => e.name), ['a/b', 'a/x.txt']);
    expect(parentInArchive('a/b'), 'a');
    expect(parentInArchive('a'), '');
  });

  test('isEntrySelected matches entries and folder contents', () {
    expect(isEntrySelected('a/x.txt', null), isTrue);
    expect(isEntrySelected('a/x.txt', {'a'}), isTrue);
    expect(isEntrySelected('a/', {'a'}), isTrue);
    expect(isEntrySelected('ab/x.txt', {'a'}), isFalse);
    expect(isEntrySelected('b.txt', {'a/x.txt'}), isFalse);
  });

  test('extractZip with only extracts just the chosen entries', () {
    final zip = joinPath(tmp.path, 't.zip');
    final archive = Archive()
      ..addFile(ArchiveFile.string('keep/one.txt', 'one'))
      ..addFile(ArchiveFile.string('keep/two.txt', 'two'))
      ..addFile(ArchiveFile.string('skip.txt', 'no'));
    File(zip).writeAsBytesSync(ZipEncoder().encode(archive));
    final dest = joinPath(tmp.path, 'out');
    extractZip(zip, dest, only: {'keep'});
    expect(File(joinPath(joinPath(dest, 'keep'), 'two.txt')).readAsStringSync(), 'two');
    expect(File(joinPath(dest, 'skip.txt')).existsSync(), isFalse);
    expect(isZipPath('app.APK'), isTrue);
  });

  test('rotateImageBytes swaps width and height', () {
    final png = img.encodePng(img.Image(width: 4, height: 2));
    final out = img.decodePng(rotateImageBytes(Uint8List.fromList(png), 'png', 90))!;
    expect((out.width, out.height), (2, 4));
  });

  test('outsideSpans keeps start and end around the removed middle', () {
    const s = Duration(seconds: 2), e = Duration(seconds: 5), total = Duration(seconds: 10);
    expect(outsideSpans(s, e, total: total), [(null, s), (e, null)]);
    expect(outsideSpans(null, e, total: total), [(e, null)]);
    expect(outsideSpans(s, total, total: total), [(null, s)]);
    expect(outsideSpans(null, total, total: total), isEmpty);
  });
}
