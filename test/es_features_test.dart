import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/archive_multi.dart' show PackLevel;
import 'package:nexa_files/core/archive_ops.dart';
import 'package:nexa_files/core/entry_info.dart';
import 'package:nexa_files/core/file_kinds.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/search_filter.dart';

// Recursos trazidos do ES File Explorer: busca avançada, lista de ocultos, histórico da área de
// transferência, detalhes de vários itens, compressão e cor do app.

void main() {
  late Directory tmp;
  String p(String rel) => joinPath(tmp.path, rel.replaceAll('/', Platform.pathSeparator));
  void write(String rel, int bytes) => File(p(rel))
    ..createSync(recursive: true)
    ..writeAsBytesSync(List.filled(bytes, 65));

  setUp(() => tmp = Directory.systemTemp.createTempSync('nexa_es_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  group('busca avançada', () {
    final now = DateTime(2026, 12, 12, 15);
    bool match(SearchFilter f, {String path = 'a.jpg', bool isDir = false, int size = 1000, DateTime? modified}) =>
        f.matches(path: path, isDir: isDir, size: size, modified: modified ?? now);

    test('sem filtro aceita tudo, inclusive pastas', () {
      const f = SearchFilter();
      expect(f.isEmpty, isTrue);
      expect(match(f, isDir: true, path: 'Fotos'), isTrue);
      expect(match(f, modified: DateTime(1990)), isTrue);
    });

    test('tipo e tamanho deixam pastas de fora', () {
      expect(match(const SearchFilter(kind: FileKind.image), isDir: true, path: 'x.jpg'), isFalse);
      expect(match(const SearchFilter(minBytes: 1), isDir: true), isFalse);
      expect(match(SearchFilter(days: (from: DateTime(2026, 12, 6), to: DateTime(2026, 12, 12))), isDir: true), isTrue);
    });

    test('tipo', () {
      const f = SearchFilter(kind: FileKind.video);
      expect(match(f, path: 'filme.mkv'), isTrue);
      expect(match(f, path: 'foto.jpg'), isFalse);
    });

    test('tamanho mínimo e máximo são inclusivos', () {
      const f = SearchFilter(minBytes: 100, maxBytes: 200);
      expect(
        [match(f, size: 99), match(f, size: 100), match(f, size: 200), match(f, size: 201)],
        [false, true, true, false],
      );
    });

    test('de um dia a outro, com os dois inteiros', () {
      final f = SearchFilter(days: (from: DateTime(2026, 3), to: DateTime(2026, 3, 10)));
      expect(match(f, modified: DateTime(2026, 2, 28, 23, 59, 59)), isFalse);
      expect(match(f, modified: DateTime(2026, 3)), isTrue);
      expect(match(f, modified: DateTime(2026, 3, 10, 23, 59, 59)), isTrue);
      expect(match(f, modified: DateTime(2026, 3, 11)), isFalse);
      expect(f.copyWith(days: () => null).isEmpty, isTrue);
    });

    test('atalhos de data', () {
      final at = DateTime(2026, 1, 1, 9); // quinta
      expect(presetDays(DayPreset.today, at), (from: DateTime(2026), to: DateTime(2026)));
      expect(presetDays(DayPreset.yesterday, at), (from: DateTime(2025, 12, 31), to: DateTime(2025, 12, 31)));
      expect(presetDays(DayPreset.week, at), (from: DateTime(2025, 12, 28), to: DateTime(2026)));
      expect(presetDays(DayPreset.week, at, firstWeekday: 1), (from: DateTime(2025, 12, 29), to: DateTime(2026)));
      expect(presetDays(DayPreset.lastMonth, at), (from: DateTime(2025, 12), to: DateTime(2025, 12, 31)));
      expect(presetDays(DayPreset.lastYear, at), (from: DateTime(2025), to: DateTime(2025, 12, 31)));
    });

    test('copyWith limpa campos com () => null', () {
      const f = SearchFilter(kind: FileKind.audio, minBytes: 5);
      final g = f.copyWith(kind: () => null);
      expect([g.kind, g.minBytes], [null, 5]);
    });

    test('a varredura por nome aplica o filtro', () {
      write('nota grande.txt', 3000);
      write('nota pequena.txt', 10);
      write('nota.jpg', 3000);
      Directory(p('notas')).createSync();
      String names(SearchFilter f) =>
          (searchByName(tmp.path, 'nota', (_) {}, filter: f).map((i) => i.name).toList()..sort()).join('|');
      expect(names(const SearchFilter()), 'nota grande.txt|nota pequena.txt|nota.jpg|notas');
      expect(names(const SearchFilter(kind: FileKind.document, minBytes: 1000)), 'nota grande.txt');
    });
  });

  group('lista de ocultos', () {
    FsEntry e(String path) => FsEntry(path: path, isDir: false, size: 0, modified: DateTime(2026));

    test('tira só os caminhos marcados', () {
      final list = [e('/s/a.txt'), e('/s/b.txt'), e('/s/c')];
      expect(withoutHiddenPaths(list, const ['/s/b.txt', '/s/c/'], ignoreCase: false).map((x) => x.name), ['a.txt']);
      expect(withoutHiddenPaths(list, const []), same(list));
    });

    test('no Windows ignora maiúsculas e o tipo de barra', () {
      final list = [e(r'C:\Users\Foto.JPG'), e(r'C:\Users\outra.jpg')];
      expect(withoutHiddenPaths(list, const ['c:/users/foto.jpg'], ignoreCase: true).map((x) => x.name), ['outra.jpg']);
      expect(withoutHiddenPaths(list, const ['c:/users/foto.jpg'], ignoreCase: false).length, 2);
    });
  });

  test('histórico da área de transferência: mais novo no topo, sem repetidos, até 10', () {
    var h = <ClipboardData>[];
    for (var i = 0; i < 12; i++) {
      h = pushClipHistory(h, ClipboardData(['/f$i'], cut: false));
    }
    expect(h.length, clipHistoryMax);
    expect(h.first.paths, ['/f11']);
    h = pushClipHistory(h, const ClipboardData(['/f5'], cut: false));
    expect(h.first.paths, ['/f5']);
    expect(h.where((c) => c.paths.first == '/f5').length, 1, reason: 'o mesmo conjunto sobe, não duplica');
    h = pushClipHistory(h, const ClipboardData(['/f5'], cut: true));
    expect(h.where((c) => c.paths.first == '/f5').length, 2, reason: 'recortar é outra operação');
  });

  test('detalhes de vários itens: soma, contagens e pasta em comum', () {
    write('a/1.txt', 10);
    write('a/b/2.txt', 20);
    write('3.txt', 5);
    Directory(p('vazia')).createSync();
    final (bytes, files, dirs) = treeStats([p('a'), p('3.txt'), p('vazia')], (_) {});
    expect([bytes, files, dirs], [35, 3, 3]); // a, a/b e vazia
    expect(commonParent([p('a/1.txt'), p('a/b/2.txt')]), p('a'));
    expect(commonParent([p('a/b/2.txt'), p('3.txt')]), tmp.path);
    expect(commonParent([p('3.txt')]), tmp.path);
  });

  test('ZIP: compressão máxima gera arquivo menor que a rápida e ambos abrem', () {
    File(p('texto.txt')).writeAsStringSync(List.generate(20000, (i) => 'linha $i ${i * 7 % 13}\n').join());
    final fast = createZip([p('texto.txt')], p('rapida.zip'), (_) {}, level: PackLevel.fast.deflate);
    final max = createZip([p('texto.txt')], p('maxima.zip'), (_) {}, level: PackLevel.max.deflate);
    expect(File(max).lengthSync(), lessThanOrEqualTo(File(fast).lengthSync()));
    expect(listZip(max).single.size, File(p('texto.txt')).lengthSync());
  });

  test('Settings: compressão e cor do app fazem ida e volta e têm padrão quando faltam', () {
    const custom = Settings(packLevel: PackLevel.max, seedColor: 0xFF00897B);
    final back = Settings.fromJson(jsonDecode(jsonEncode(custom.toJson())) as Map<String, dynamic>);
    expect(back.toJson(), custom.toJson());
    final d = Settings.fromJson(const {});
    expect([d.packLevel, d.seedColor], [PackLevel.normal, defaultSeedColor]);
    expect(Settings.fromJson(const {'packLevel': 'ultra'}).packLevel, PackLevel.normal);
  });

  group('EXIF', () {
    test('data, câmera e GPS (sul/oeste negativos) lidos só do começo do JPEG', () {
      final image = img.Image(width: 8, height: 8);
      image.exif.imageIfd['Make'] = 'Samsung';
      image.exif.imageIfd['Model'] = 'Galaxy S24';
      image.exif.exifIfd['DateTimeOriginal'] = '2024:05:01 12:34:56';
      image.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('S');
      image.exif.gpsIfd['GPSLatitude'] = img.IfdValueRational.list([
        img.Rational(23, 1),
        img.Rational(30, 1),
        img.Rational(0, 1),
      ]);
      image.exif.gpsIfd['GPSLongitudeRef'] = img.IfdValueAscii('W');
      image.exif.gpsIfd['GPSLongitude'] = img.IfdValueRational.list([
        img.Rational(46, 1),
        img.Rational(36, 1),
        img.Rational(0, 1),
      ]);
      final s = exifSummary(img.encodeJpg(image))!;
      expect([s.taken, s.make, s.model], ['01/05/2024 12:34', 'Samsung', 'Galaxy S24']);
      expect(s.lat, closeTo(-23.5, 1e-9));
      expect(s.lon, closeTo(-46.6, 1e-9));
    });

    test('JPEG sem EXIF e formato de data desconhecido', () {
      expect(exifSummary(img.encodeJpg(img.Image(width: 4, height: 4))), isNull);
      expect(formatExifDate('ontem'), 'ontem');
      expect(formatExifDate(null), isNull);
    });
  });
}
