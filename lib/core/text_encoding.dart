import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../l10n/l10n.dart';

/// Codificações que o editor de texto abre e salva.
enum TextEnc {
  utf8('UTF-8'),
  latin1('ISO-8859-1'),
  win1252('Windows-1252'),
  utf16le('UTF-16 LE'),
  utf16be('UTF-16 BE');

  const TextEnc(this.label);
  final String label;
}

// Windows-1252 nos bytes 0x80–0x9F (o resto coincide com o ISO-8859-1). 0 = indefinido.
const _cp1252 = [
  0x20AC, 0, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0, 0x017D, 0, //
  0, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, 0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0, 0x017E, 0x0178,
];

/// Codificação provável e se o arquivo tem BOM. Sem BOM: UTF-8 se for válido; senão Windows-1252
/// (o "ANSI" dos arquivos antigos do Windows, superconjunto prático do Latin-1).
(TextEnc, bool bom) detectEncoding(Uint8List b) {
  if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) return (TextEnc.utf8, true);
  if (b.length >= 2 && b[0] == 0xFF && b[1] == 0xFE) return (TextEnc.utf16le, true);
  if (b.length >= 2 && b[0] == 0xFE && b[1] == 0xFF) return (TextEnc.utf16be, true);
  try {
    utf8.decode(b);
    return (TextEnc.utf8, false);
  } on FormatException {
    return (TextEnc.win1252, false);
  }
}

/// O começo do arquivo parece texto (código, configuração)?
Future<bool> looksLikeText(String path) async {
  final raf = await File(path).open();
  try {
    final b = await raf.read(8192);
    if (b.isEmpty) return false;
    if (detectEncoding(b).$2) return true; // tem marca de texto
    var odd = 0;
    for (final c in b) {
      if (c == 0) return false;
      if (c < 32 && c != 9 && c != 10 && c != 13 && c != 12 && c != 27) odd++;
    }
    return odd * 100 < b.length;
  } finally {
    await raf.close();
  }
}

/// Texto de [b] em [enc], sem o BOM.
String decodeText(Uint8List b, TextEnc enc) {
  switch (enc) {
    case TextEnc.utf8:
      final start = b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF ? 3 : 0;
      // allowMalformed: um byte inválido não impede de ler o resto do arquivo.
      return utf8.decode(b.sublist(start), allowMalformed: true);
    case TextEnc.latin1:
      return latin1.decode(b);
    case TextEnc.win1252:
      return String.fromCharCodes([
        for (final c in b) c >= 0x80 && c <= 0x9F && _cp1252[c - 0x80] != 0 ? _cp1252[c - 0x80] : c,
      ]);
    case TextEnc.utf16le || TextEnc.utf16be:
      final le = enc == TextEnc.utf16le;
      final bomLen = b.length >= 2 && (le ? b[0] == 0xFF && b[1] == 0xFE : b[0] == 0xFE && b[1] == 0xFF) ? 2 : 0;
      final units = <int>[
        for (var i = bomLen; i + 1 < b.length; i += 2) le ? b[i] | b[i + 1] << 8 : b[i] << 8 | b[i + 1],
      ];
      return String.fromCharCodes(units);
  }
}

/// Bytes de [text] em [enc]. UTF-16 sempre leva BOM; UTF-8 só com [bom].
/// Lança [FormatException] se houver caractere que a codificação não representa.
Uint8List encodeText(String text, TextEnc enc, {bool bom = false}) {
  switch (enc) {
    case TextEnc.utf8:
      return Uint8List.fromList([
        if (bom) ...[0xEF, 0xBB, 0xBF],
        ...utf8.encode(text),
      ]);
    case TextEnc.latin1:
      return _singleByte(text, (c) => c <= 0xFF ? c : null, enc);
    case TextEnc.win1252:
      final back = {for (var i = 0; i < 32; i++) _cp1252[i]: i + 0x80}..remove(0);
      return _singleByte(text, (c) => back[c] ?? (c <= 0xFF && (c < 0x80 || c > 0x9F) ? c : null), enc);
    case TextEnc.utf16le || TextEnc.utf16be:
      final le = enc == TextEnc.utf16le;
      final out = BytesBuilder()..add(le ? [0xFF, 0xFE] : [0xFE, 0xFF]);
      for (final u in text.codeUnits) {
        out.add(le ? [u & 0xFF, u >> 8] : [u >> 8, u & 0xFF]);
      }
      return out.takeBytes();
  }
}

Uint8List _singleByte(String text, int? Function(int) map, TextEnc enc) {
  final out = Uint8List(text.runes.length);
  var i = 0;
  for (final r in text.runes) {
    final b = map(r);
    if (b == null) throw FormatException(currentL10n.coreEncodingNoChar(String.fromCharCode(r), enc.label));
    out[i++] = b;
  }
  return out;
}

/// Substitui todas as ocorrências de [re] em [text], expandindo `$1`…`$9`, `$&` (o trecho todo) e `$$`.
String regexReplaceAll(String text, RegExp re, String replacement) =>
    text.replaceAllMapped(re, (m) => expandReplacement(m, replacement));

String expandReplacement(Match m, String replacement) => replacement.replaceAllMapped(RegExp(r'\$(\$|&|\d)'), (t) {
  final g = t[1]!;
  if (g == r'$') return r'$';
  if (g == '&') return m[0]!;
  final n = int.parse(g);
  return n <= m.groupCount ? (m[n] ?? '') : t[0]!;
});
