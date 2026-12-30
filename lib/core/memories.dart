import 'analysis.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'storage_index.dart';

/// Fotos da mesma data em outros anos: [years] = há quantos anos.
typedef Memory = ({int years, int year, List<AnalysisItem> photos});

final _inName = RegExp(r'(?<!\d)((?:19|20)\d\d)([-_.]?)(0[1-9]|1[0-2])\2(0[1-9]|[12]\d|3[01])(?!\d)');

/// O dia em que a foto foi tirada. O nome vale mais que a data do arquivo, que muda ao copiar ou baixar.
DateTime photoDay(String name, DateTime modified) {
  final m = _inName.firstMatch(name);
  if (m == null) return modified;
  final day = DateTime(int.parse(m[1]!), int.parse(m[3]!), int.parse(m[4]!));
  // 31 de junho não existe, e foto do futuro é número que só parece data.
  return day.day == int.parse(m[4]!) && day.isBefore(modified.add(const Duration(days: 2))) ? day : modified;
}

bool _isScreenshot(String path) => path.toLowerCase().contains('screenshot');

/// As lembranças de [today], do ano mais recente para trás. Em 28 de fevereiro entram também as do dia 29, que só
/// existe de quatro em quatro anos. Prints ficam de fora: não são lembrança.
List<Memory> memoriesOf(Iterable<AnalysisItem> photos, DateTime today, {List<String> hidden = const []}) {
  final leap = DateTime(today.year, 2, 29).month == 2;
  final days = {today.day, if (today.month == 2 && today.day == 28 && !leap) 29};
  final byYear = <int, List<(DateTime, AnalysisItem)>>{};
  for (final p in photos) {
    final modified = p.modified;
    if (modified == null) continue;
    final day = photoDay(p.name, modified);
    if (day.month != today.month || !days.contains(day.day) || day.year >= today.year) continue;
    if (_isScreenshot(p.path) || hidden.any((h) => isWithin(h, p.path))) continue;
    (byYear[day.year] ??= []).add((modified, p));
  }
  final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final y in years)
      (
        years: today.year - y,
        year: y,
        photos: [for (final (_, p) in byYear[y]!..sort((a, b) => a.$1.compareTo(b.$1))) p],
      ),
  ];
}

/// Para o isolate do índice.
List<Memory> Function(StorageIndex) memoriesQuery(String root, DateTime today, List<String> hidden) =>
    (idx) =>
        memoriesOf(idx.filesOfKind(root, FileKind.image, skipNomedia: true, skipStickers: true), today, hidden: hidden);
