import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/ui/analysis/photo_grid.dart';

void main() {
  test('agrupa itens seguidos do mesmo mês, sem data à parte', () {
    final s = monthSections([
      DateTime(2026, 12, 17, 10),
      DateTime(2026, 12, 1),
      DateTime(2026, 11, 30),
      null,
      null,
      DateTime(2025, 12, 5),
    ]);
    expect(s.map((e) => (e.month, e.start, e.count)), [
      (DateTime(2026, 12), 0, 2),
      (DateTime(2026, 11), 2, 1),
      (null, 3, 2),
      (DateTime(2025, 12), 5, 1),
    ]);
    expect(monthSections(const []), isEmpty);
  });
}
