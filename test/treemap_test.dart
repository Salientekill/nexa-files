import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/ui/analysis/treemap.dart';

void main() {
  const area = Size(340, 560);

  test('blocos pequenos demais viram um só, e todos os mostrados são legíveis', () {
    final sizes = [1200, 700, 315, 222, 20, 12, 5, 3, 1, 1];
    final bytes = sizes.fold(0, (a, b) => a + b);
    final (shown, rects) = Treemap.layout(sizes, bytes, area);
    expect(shown, inInclusiveRange(3, 6));
    expect(rects.length, shown + 1); // o último é o dos menores
    expect(rects.every((r) => r.width >= 64 && r.height >= 46), isTrue);
  });
  test('sem sobra não há bloco de menores; um gigante não trava o cálculo', () {
    expect(Treemap.layout([5, 5], 10, area).$2.length, 2);
    final (shown, rects) = Treemap.layout([1000000, 1, 1], 1000002, area);
    expect((shown, rects.length), (1, 2));
    expect(Treemap.layout([], 0, area).$2, isEmpty);
    expect(Treemap.layout([0, 0], 0, area).$2, isEmpty);
  });
}
