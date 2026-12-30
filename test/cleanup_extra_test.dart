import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/file_kinds.dart';
import 'package:nexa_files/core/search_filter.dart';
import 'package:nexa_files/core/similar_images.dart';

AnalysisItem _item(String path, {int days = 0, int size = 10, int group = 1}) => AnalysisItem(
  path: path,
  size: size,
  group: group,
  modified: DateTime(2026, 12, 12).subtract(Duration(days: days)),
);

/// Gradiente horizontal (claro -> escuro, ou o contrário com [flip]) com um leve ruído em [noise].
Uint8List _gradient({bool flip = false, int noise = 0}) {
  final im = img.Image(width: 36, height: 32, numChannels: 4);
  for (var y = 0; y < 32; y++) {
    for (var x = 0; x < 36; x++) {
      final v = ((flip ? 35 - x : x) * 7 + (x * y % 7 == 0 ? noise : 0)).clamp(0, 255);
      im.setPixelRgba(x, y, v, v, v, 255);
    }
  }
  return im.getBytes(order: img.ChannelOrder.rgba);
}

void main() {
  group('duplicados: qual cópia manter', () {
    // Lista como vem de duplicatesJob: a mais antiga primeiro.
    final group = [
      _item('/s/Fotos/antiga/a.jpg', days: 30),
      _item('/s/b.jpg', days: 10),
      _item('/s/Download/zz/nova.jpg', days: 1),
    ];

    test('regras', () {
      expect(duplicateKeepers(group)[1], '/s/Fotos/antiga/a.jpg');
      expect(duplicateKeepers(group, rule: KeepRule.newest)[1], '/s/Download/zz/nova.jpg');
      expect(duplicateKeepers(group, rule: KeepRule.shortestPath)[1], '/s/b.jpg');
      expect(duplicateKeepers(group, rule: KeepRule.inFolder, folder: '/s/Download')[1], '/s/Download/zz/nova.jpg');
      // Nenhuma cópia na pasta: fica a mais antiga.
      expect(duplicateKeepers(group, rule: KeepRule.inFolder, folder: '/s/Outra')[1], '/s/Fotos/antiga/a.jpg');
    });

    test('o plano remove todas menos a escolhida e nunca toca pastas de projeto', () {
      final plan = planDuplicateRemoval([...group, _item('/s/node_modules/c.jpg')], rule: KeepRule.newest);
      expect(plan.map((d) => d.path), ['/s/Fotos/antiga/a.jpg', '/s/b.jpg']);
    });
  });

  group('imagens semelhantes', () {
    test('Hamming', () {
      expect(hammingDistance(0, 0), 0);
      expect(hammingDistance(0, 7), 3);
      expect(hammingDistance(-1, 0), 64);
    });

    test('dHash aproxima variações e separa imagens diferentes', () {
      final a = dHash(_gradient()), b = dHash(_gradient(noise: 6)), c = dHash(_gradient(flip: true));
      expect(hammingDistance(a, b), lessThanOrEqualTo(similarMaxDistance));
      expect(hammingDistance(a, c), greaterThan(similarMaxDistance));
    });

    test('agrupa quem se parece com a primeira e descarta os sozinhos', () {
      // 0~1 e 0~2 (2 bits); 3 longe de todos.
      final groups = groupSimilar([0x0, 0x3, 0xC, -1], maxDistance: 2);
      expect(groups, [
        [0, 1, 2],
      ]);
    });
  });

  group('filtros de Recentes', () {
    final now = DateTime(2026, 12, 12, 15);
    final items = [_item('/s/foto.jpg', days: 0), _item('/s/doc.pdf', days: 3), _item('/s/video.mp4', days: 20)];

    test('janela de dias segue o filtro de data', () {
      expect(recentWindowDays(const SearchFilter(), 7), 7);
      expect(
        recentWindowDays(SearchFilter(days: (from: DateTime(2026, 11, 13), to: DateTime(2026, 11, 20))), 7, now: now),
        30,
      );
    });

    test('tipo e período', () {
      expect(filterRecent(items, const SearchFilter()), same(items));
      expect(filterRecent(items, const SearchFilter(kind: FileKind.image)).map((i) => i.path), ['/s/foto.jpg']);
      expect(
        filterRecent(
          items,
          SearchFilter(days: (from: DateTime(2026, 12, 6), to: DateTime(2026, 12, 12))),
        ).map((i) => i.path),
        ['/s/foto.jpg', '/s/doc.pdf'],
      );
    });
  });
}
