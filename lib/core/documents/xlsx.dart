import 'dart:math';
import 'dart:typed_data';

import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

import 'zip_doc.dart';

class Sheet {
  const Sheet(this.name, this.rows, {this.truncated = false});
  final String name;
  final List<List<String>> rows;
  final bool truncated; // passou de [maxSheetRows] ou [_maxCols]
}

const maxSheetRows = 10000, _maxCols = 200, _maxCells = 3000000;

/// Planilhas com os valores como a pessoa os vê no Excel: datas, porcentagens e o último resultado das fórmulas.
/// [dayFirst]: dia/mês e vírgula decimal.
List<Sheet> readXlsx(Uint8List bytes, {required bool dayFirst}) {
  final zip = ZipDoc(bytes);
  const main = 'xl/workbook.xml';
  final book = zip.xml(main)?.rootElement;
  if (book == null) throw const FormatException('não é uma planilha do Excel');
  final rels = zip.rels(main);
  final shared = [
    for (final si in zip.xml('xl/sharedStrings.xml')?.rootElement.childElements ?? const <XmlElement>[])
      // rPh: a pronúncia do japonês, que o Excel não mostra na célula.
      si.all('t').where((t) => t.parentElement?.localName != 'rPh').map((t) => t.innerText).join(),
  ];
  final formats = _formats(zip);
  final flag = book.child('workbookPr')?.getAttribute('date1904');
  final since1904 = flag == '1' || flag == 'true';

  String show(String raw, String type, int style) {
    if (type == 's') return shared.elementAtOrNull(int.tryParse(raw) ?? shared.length) ?? '';
    if (type == 'b') return raw == '1' ? '✓' : '✗';
    if (type == 'str' || type == 'inlineStr' || type == 'e') return raw;
    final n = double.tryParse(raw);
    if (n == null) return raw;
    return _number(n, formats.elementAtOrNull(style) ?? _Kind.number, since1904, dayFirst);
  }

  // Poucos bytes podem pedir milhões de células vazias: o limite vale para a pasta de trabalho inteira.
  var cells = 0;
  bool room(int more) => (cells += more) <= _maxCells;
  final seen = <String?>{};
  return [
    for (final s in book.all('sheet'))
      if (seen.add(rels[s.rel('id')]))
        if (zip.text(rels[s.rel('id')] ?? '') case final xml?) _sheet(s.getAttribute('name') ?? '', xml, show, room),
  ];
}

Sheet _sheet(
  String name,
  String xml,
  String Function(String raw, String type, int style) show,
  bool Function(int) room,
) {
  final rows = <List<String>>[];
  var row = -1, col = -1, style = 0, type = 'n', inValue = false, cut = false;
  var value = StringBuffer();
  // Em eventos, não em árvore: uma planilha grande ocuparia centenas de MB.
  for (final e in parseEvents(xml)) {
    if (e is XmlStartElementEvent) {
      String? attr(String n) => e.attributes.where((a) => a.name == n).firstOrNull?.value;
      switch (e.localName) {
        case 'row':
          row = (int.tryParse(attr('r') ?? '') ?? row + 2) - 1;
          col = -1;
          if (row >= maxSheetRows) return Sheet(name, rows, truncated: true);
        case 'c':
          final at = _column(attr('r'));
          col = at < 0 ? col + 1 : at;
          type = attr('t') ?? 'n';
          style = int.tryParse(attr('s') ?? '') ?? 0;
          value = StringBuffer();
        case 'v' || 't':
          inValue = !e.isSelfClosing;
      }
    } else if (e is XmlTextEvent && inValue) {
      value.write(e.value);
    } else if (e is XmlCDATAEvent && inValue) {
      value.write(e.value);
    } else if (e is XmlEndElementEvent) {
      if (e.localName == 'v' || e.localName == 't') inValue = false;
      if (e.localName != 'c' || value.isEmpty || row < 0) continue;
      if (col < 0 || col >= _maxCols) {
        cut = true;
        continue;
      }
      if (row >= rows.length && !room(row + 1 - rows.length)) return Sheet(name, rows, truncated: true);
      while (rows.length <= row) {
        rows.add([]);
      }
      final line = rows[row], shown = show(value.toString(), type, style);
      if (col < line.length) {
        line[col] = shown; // célula repetida ou fora de ordem
        continue;
      }
      if (!room(col + 1 - line.length)) return Sheet(name, rows, truncated: true);
      while (line.length < col) {
        line.add('');
      }
      line.add(shown);
    }
  }
  return Sheet(name, rows, truncated: cut);
}

/// "BC12" -> 54 (a partir de 0); -1 sem referência.
int _column(String? ref) {
  var n = 0;
  for (final c in (ref ?? '').codeUnits) {
    if (c < 65 || c > 90) break;
    n = n * 26 + c - 64;
  }
  return n - 1;
}

String columnName(int i) => i < 26 ? String.fromCharCode(65 + i) : '${columnName(i ~/ 26 - 1)}${columnName(i % 26)}';

enum _Kind { number, percent, date, time, dateTime }

List<_Kind> _formats(ZipDoc zip) {
  final root = zip.xml('xl/styles.xml')?.rootElement;
  if (root == null) return const [];
  final custom = {
    for (final f in root.all('numFmt')) int.tryParse(f.getAttribute('numFmtId') ?? ''): f.getAttribute('formatCode'),
  };
  return [
    for (final x in root.child('cellXfs')?.childElements ?? const <XmlElement>[])
      _kindOf(int.tryParse(x.getAttribute('numFmtId') ?? '') ?? 0, custom),
  ];
}

_Kind _kindOf(int id, Map<int?, String?> custom) {
  final code = custom[id];
  if (code == null) {
    return switch (id) {
      9 || 10 => _Kind.percent,
      >= 14 && <= 17 => _Kind.date,
      >= 18 && <= 21 || >= 45 && <= 47 => _Kind.time,
      22 => _Kind.dateTime,
      _ => _Kind.number,
    };
  }
  // Fora textos entre aspas, [cores/idiomas] e caracteres escapados, sobram os códigos.
  final c = code
      .toLowerCase()
      .replaceAll(RegExp(r'"[^"]*"|\[(?![hms]+\])[^\]]*\]|\\.|_.|\*.|general'), '')
      .split(';')
      .first;
  final time = c.contains(RegExp('[hs]'));
  final date = c.contains(RegExp('[yd]')) || (c.contains('m') && !time);
  if (date) return time ? _Kind.dateTime : _Kind.date;
  if (time) return _Kind.time;
  return c.contains('%') ? _Kind.percent : _Kind.number;
}

String _number(double n, _Kind kind, bool since1904, bool dayFirst) {
  String plain(double v) {
    if (!v.isFinite) return '$v';
    if (v == v.roundToDouble() && v.abs() < 1e15) return v.toInt().toString();
    final s = double.parse(v.toStringAsPrecision(15)).toString(); // 0.1+0.2 vira 0.3, como no Excel
    return dayFirst ? s.replaceAll('.', ',') : s;
  }

  if (kind == _Kind.percent) return '${plain(double.parse((n * 100).toStringAsFixed(2)))}%';
  if (kind == _Kind.number || n < 0 || n > 2958466) return plain(n);
  // O Excel conta 29/02/1900, que não existiu: antes dela a base anda um dia.
  final base = since1904 ? DateTime.utc(1904) : DateTime.utc(1899, 12, n < 60 ? 31 : 30);
  final d = base.add(Duration(seconds: (n * 86400).round()));
  String two(int v) => v.toString().padLeft(2, '0');
  final date = dayFirst ? '${two(d.day)}/${two(d.month)}/${d.year}' : '${two(d.month)}/${two(d.day)}/${d.year}';
  final time = '${two(d.hour)}:${two(d.minute)}${d.second == 0 ? '' : ':${two(d.second)}'}';
  return switch (kind) {
    _Kind.date => date,
    _Kind.time => time,
    _ => '$date $time',
  };
}

/// Largura de cada coluna em caracteres, pelo conteúdo das primeiras linhas.
List<int> columnWidths(Sheet sheet) {
  final out = <int>[];
  for (final row in sheet.rows.take(200)) {
    for (final (i, cell) in row.indexed) {
      if (i == out.length) out.add(4);
      out[i] = max(out[i], min(cell.length, 32));
    }
  }
  final widest = sheet.rows.fold(0, (m, r) => max(m, r.length));
  return [...out, for (var i = out.length; i < widest; i++) 8];
}
