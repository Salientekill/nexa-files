import '../l10n/l10n.dart';

/// "1-3, 5, 8-" -> [1, 2, 3, 5, 8, ..., total] (páginas a partir de 1, na ordem digitada, sem repetir).
/// "8-" vai até o fim; "-3" começa do início. Lança [FormatException] com mensagem no idioma do app.
List<int> parsePageRanges(String text, int total) {
  final out = <int>[];
  final seen = <int>{};
  final parts = text.split(RegExp(r'[,;\s]+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) throw FormatException(currentL10n.corePagesEmpty);
  int page(String s) {
    final n = int.tryParse(s);
    if (n == null) throw FormatException(currentL10n.corePageNotNumber(s));
    if (n < 1 || n > total) throw FormatException(currentL10n.corePageMissing('$n', '$total'));
    return n;
  }

  for (final p in parts) {
    final dash = p.indexOf('-');
    final (from, to) = dash < 0
        ? (page(p), page(p))
        : (dash == 0 ? 1 : page(p.substring(0, dash)), dash == p.length - 1 ? total : page(p.substring(dash + 1)));
    if (from > to) throw FormatException(currentL10n.corePageRangeReversed(p));
    for (var i = from; i <= to; i++) {
      if (seen.add(i)) out.add(i);
    }
  }
  return out;
}
