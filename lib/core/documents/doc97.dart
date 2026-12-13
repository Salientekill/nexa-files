import 'dart:math';
import 'dart:typed_data';

import '../docx.dart' show DocxParagraph, DocxRun;

// Texto de .doc (Word 97–2003): um "disco" OLE dentro do arquivo, com o texto espalhado em pedaços.
// Formatação e imagens ficam de fora; células de tabela viram texto separado por tabulação.

const _notDoc = FormatException('não é um .doc do Word 97–2003');

List<DocxParagraph> readDoc(Uint8List bytes) {
  final ole = _Ole(bytes);
  final word = ole.stream('WordDocument');
  if (word == null || word.length < 0x1AA) throw _notDoc;
  final fib = ByteData.sublistView(word);
  if (fib.getUint16(0, Endian.little) != 0xA5EC || fib.getUint16(2, Endian.little) < 0xC1) throw _notDoc;
  final flags = fib.getUint16(0x0A, Endian.little);
  if (flags & 0x0100 != 0) throw const FormatException('documento com senha');
  final table = ole.stream(flags & 0x0200 != 0 ? '1Table' : '0Table');
  if (table == null) throw _notDoc;
  final body = fib.getUint32(0x4C, Endian.little); // depois do corpo vêm notas, cabeçalhos e comentários
  final clx = (fib.getUint32(0x1A2, Endian.little), fib.getUint32(0x1A6, Endian.little));
  return _paragraphs(_pieces(word, table, clx, body));
}

String _pieces(Uint8List word, Uint8List table, (int, int) clx, int body) {
  final (at, size) = clx;
  if (size == 0 || at + size > table.length) throw _notDoc;
  final d = ByteData.sublistView(table, at, at + size);
  var p = 0;
  while (p + 3 <= size && d.getUint8(p) == 1) {
    p += 3 + d.getUint16(p + 1, Endian.little);
  }
  if (p + 5 > size || d.getUint8(p) != 2) throw _notDoc;
  final lcb = d.getUint32(p + 1, Endian.little), n = (lcb - 4) ~/ 12;
  p += 5;
  if (lcb < 4 || p + lcb > size) throw _notDoc;
  final out = StringBuffer();
  // Pedaços podem apontar todos para o mesmo lugar: o texto nunca passa do que cabe no arquivo.
  var left = min(body, word.length);
  for (var i = 0; i < n && left > 0; i++) {
    final chars = d.getUint32(p + 4 * (i + 1), Endian.little) - d.getUint32(p + 4 * i, Endian.little);
    final fc = d.getUint32(p + 4 * (n + 1) + 8 * i + 2, Endian.little);
    final narrow = fc & 0x40000000 != 0;
    final start = narrow ? (fc & 0x3FFFFFFF) ~/ 2 : fc & 0x3FFFFFFF;
    if (chars < 0 || start + chars * (narrow ? 1 : 2) > word.length) throw _notDoc;
    final take = min(chars, left);
    left -= take;
    for (var c = 0; c < take; c++) {
      out.writeCharCode(narrow ? _cp1252(word[start + c]) : word[start + 2 * c] | word[start + 2 * c + 1] << 8);
    }
  }
  return out.toString();
}

const _high = [
  0x20AC,
  0x81,
  0x201A,
  0x192,
  0x201E,
  0x2026,
  0x2020,
  0x2021,
  0x2C6,
  0x2030,
  0x160,
  0x2039,
  0x152,
  0x8D,
  0x17D,
  0x8F, //
  0x90, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, 0x2DC, 0x2122, 0x161, 0x203A, 0x153, 0x9D, 0x17E, 0x178,
];
int _cp1252(int b) => b >= 0x80 && b < 0xA0 ? _high[b - 0x80] : b;

List<DocxParagraph> _paragraphs(String text) {
  final out = <DocxParagraph>[];
  final fields = <bool>[]; // campo aberto: true = já no resultado (o que aparece); false = no código
  var line = StringBuffer();
  var cellEnd = false;
  void flush() {
    out.add(DocxParagraph([DocxRun(line.toString().trimRight())]));
    line = StringBuffer();
  }

  for (final c in text.codeUnits) {
    final afterCell = cellEnd;
    cellEnd = c == 0x07;
    if (c == 0x13) {
      fields.add(false);
    } else if (c == 0x14) {
      if (fields.isNotEmpty) fields.last = true;
    } else if (c == 0x15) {
      if (fields.isNotEmpty) fields.removeLast();
    } else if (fields.contains(false)) {
      continue;
    } else if (c == 0x07) {
      // Fim de célula; dois seguidos, fim da linha da tabela.
      if (afterCell) {
        flush();
        cellEnd = false;
      } else {
        line.write('\t');
      }
    } else if (c == 0x0D || c == 0x0C) {
      flush();
    } else if (c == 0x0B) {
      line.write('\n');
    } else if (c == 0x1E) {
      line.write('-');
    } else if (c == 0x09 || c >= 0x20) {
      line.writeCharCode(c);
    }
  }
  if (line.isNotEmpty) flush();
  return out;
}

/// O mínimo do formato OLE (Compound File): achar uma parte pelo nome.
class _Ole {
  _Ole(this._b) : _d = ByteData.sublistView(_b) {
    if (_b.length < 512 || _d.getUint32(0) != 0xD0CF11E0) throw _notDoc;
    final shift = _d.getUint16(30, Endian.little);
    if (shift != 9 && shift != 12) throw _notDoc;
    _sector = 1 << shift;
    final difat = [for (var i = 0; i < 109; i++) _d.getUint32(76 + 4 * i, Endian.little)];
    // Arquivos grandes continuam a lista em setores próprios.
    for (var s = _d.getUint32(68, Endian.little), n = 0; s < _end && n < _b.length ~/ _sector; n++) {
      final part = _u32(_at(s));
      difat.addAll(part.take(part.length - 1));
      s = part.last;
    }
    for (final s in difat.toSet()) {
      if (s < _end) _fat.addAll(_u32(_at(s)));
    }
    _mini = _u32(_chain(_d.getUint32(60, Endian.little)));
    final dir = _chain(_d.getUint32(48, Endian.little));
    for (var i = 0; i + 128 <= dir.length; i += 128) {
      final e = ByteData.sublistView(dir, i, i + 128);
      final len = e.getUint16(64, Endian.little);
      if (len < 2 || len > 64) continue;
      final name = String.fromCharCodes([for (var c = 0; c < len - 2; c += 2) e.getUint16(c, Endian.little)]);
      final start = e.getUint32(116, Endian.little), size = e.getUint32(120, Endian.little);
      if (e.getUint8(66) == 5) {
        _root = _chain(start);
      } else {
        _files.putIfAbsent(name, () => (start, size));
      }
    }
  }

  static const _end = 0xFFFFFFFA; // daqui para cima são marcas, não setores
  final Uint8List _b;
  final ByteData _d;
  late final int _sector;
  final _fat = <int>[];
  List<int> _mini = const [];
  Uint8List _root = Uint8List(0); // guarda as partes menores que 4096 bytes, em blocos de 64
  final _files = <String, (int, int)>{};

  Uint8List? stream(String name) {
    final f = _files[name];
    if (f == null) return null;
    final (start, size) = f;
    if (size >= 4096) return _cut(_chain(start), size);
    final out = BytesBuilder();
    for (var s = start, n = 0; s < _end && 64 * n < size; n++) {
      if (64 * s + 64 > _root.length) break;
      out.add(Uint8List.sublistView(_root, 64 * s, 64 * s + 64));
      s = s < _mini.length ? _mini[s] : _end;
    }
    return _cut(out.takeBytes(), size);
  }

  static Uint8List _cut(Uint8List b, int size) => Uint8List.sublistView(b, 0, min(size, b.length));

  Uint8List _at(int s) {
    final i = (s + 1) * _sector;
    if (i >= _b.length) throw _notDoc;
    return Uint8List.sublistView(_b, i, min(i + _sector, _b.length));
  }

  /// Segue a lista de setores; o limite corta arquivos danificados que apontam em círculo.
  Uint8List _chain(int start) {
    final out = BytesBuilder();
    for (var s = start, n = 0; s < _end && n <= _fat.length; n++) {
      out.add(_at(s));
      if (out.length > _b.length) throw _notDoc; // setores repetidos: nenhuma parte é maior que o arquivo
      s = s < _fat.length ? _fat[s] : _end;
    }
    return out.takeBytes();
  }

  static List<int> _u32(Uint8List b) {
    final d = ByteData.sublistView(b);
    return [for (var i = 0; i + 4 <= b.length; i += 4) d.getUint32(i, Endian.little)];
  }
}
