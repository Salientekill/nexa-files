import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/documents/doc97.dart';
import 'package:nexa_files/core/documents/epub.dart';
import 'package:nexa_files/core/documents/photo_preview.dart';
import 'package:nexa_files/core/documents/pptx.dart';
import 'package:nexa_files/core/documents/xlsx.dart';
import 'package:nexa_files/core/documents/zip_doc.dart';

Uint8List _zip(Map<String, String> files) {
  final zip = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    zip.addFile(ArchiveFile.bytes(key, utf8.encode(value)));
  }
  return ZipEncoder().encodeBytes(zip);
}

String _rels(Map<String, String> r) =>
    '<Relationships>${[for (final e in r.entries) '<Relationship Id="${e.key}" Target="${e.value}"/>'].join()}</Relationships>';

void main() {
  test('xlsx: texto, número, porcentagem, data, lacunas e fórmula como no Excel', () {
    final sheets = readXlsx(
      _zip({
        'xl/workbook.xml': '<workbook xmlns:r="r"><sheets><sheet name="Contas" r:id="a"/></sheets></workbook>',
        'xl/_rels/workbook.xml.rels': _rels({'a': 'worksheets/s.xml'}),
        'xl/sharedStrings.xml': '<sst><si><t>Olá</t></si></sst>',
        'xl/styles.xml':
            '<s><numFmts><numFmt numFmtId="170" formatCode="[\$-416]d&quot; de &quot;mmm"/></numFmts>'
            '<cellXfs><xf numFmtId="0"/><xf numFmtId="10"/><xf numFmtId="14"/><xf numFmtId="170"/></cellXfs></s>',
        'xl/worksheets/s.xml':
            '<worksheet><sheetData><row r="1"><c r="A1" t="s"><v>0</v></c><c r="C1"><v>0.30000000000000004</v></c></row>'
            '<row r="3"><c r="A3" s="1"><v>0.125</v></c><c r="B3" s="2"><v>45000</v></c><c r="C3" s="3"><v>45000</v></c>'
            '<c r="D3" t="str"><f>A1</f><v>a&amp;b</v></c></row></sheetData></worksheet>',
      }),
      dayFirst: true,
    );
    expect(sheets.single.name, 'Contas');
    expect(sheets.single.rows, [
      ['Olá', '', '0,3'],
      <String>[],
      ['12,5%', '15/03/2023', '15/03/2023', 'a&b'],
    ]);
    expect([columnName(0), columnName(25), columnName(26), columnName(701)], ['A', 'Z', 'AA', 'ZZ']);
  });

  test('arquivo feito para estourar a memória para no limite', () {
    final bomb = _zip({'a.xml': '0' * (4 << 20)}); // 4 MB viram uns 4 KB
    expect(bomb.length, lessThan(20000));
    expect(() => ZipDoc(bomb, maxTotal: 1 << 20).bytes('a.xml'), throwsFormatException);
    expect(ZipDoc(bomb).bytes('a.xml'), hasLength(4 << 20));
    final tree = _zip({'a.xml': '<a>${'0' * ZipDoc.maxTree}</a>'});
    expect(() => ZipDoc(tree).xml('a.xml'), throwsFormatException);

    final sheet = readXlsx(
      _zip({
        'xl/workbook.xml': '<workbook xmlns:r="r"><sheets><sheet name="x" r:id="a"/></sheets></workbook>',
        'xl/_rels/workbook.xml.rels': _rels({'a': 's.xml'}),
        'xl/s.xml':
            '<w><row r="1"><c r="B1"><v>1</v></c>${'<c r="A1"><v>2</v></c>' * 500}<c r="ZZZ1"><v>3</v></c></row></w>',
      }),
      dayFirst: true,
    ).single;
    expect(sheet.rows, [
      ['2', '1'],
    ]);
    expect(sheet.truncated, isTrue);
  });

  test('pptx: a caixa sem posição usa a do layout', () {
    final deck = readPptx(
      _zip({
        'ppt/presentation.xml':
            '<p xmlns:r="r"><sldIdLst><sldId id="1" r:id="a"/></sldIdLst><sldSz cx="1000" cy="500"/></p>',
        'ppt/_rels/presentation.xml.rels': _rels({'a': 'slides/s1.xml'}),
        'ppt/slides/_rels/s1.xml.rels': _rels({'l': '../slideLayouts/l1.xml'}),
        'ppt/slides/s1.xml':
            '<s><spTree><sp><nvSpPr><nvPr><ph type="title"/></nvPr></nvSpPr><spPr/>'
            '<txBody><p><r><rPr sz="3200"/><t>Oi</t></r></p></txBody></sp></spTree></s>',
        'ppt/slideLayouts/l1.xml':
            '<s><spTree><sp><nvSpPr><nvPr><ph type="title"/></nvPr></nvSpPr>'
            '<spPr><xfrm><off x="100" y="50"/><ext cx="800" cy="100"/></xfrm></spPr></sp></spTree></s>',
      }),
    );
    final box = deck.slides.single.single;
    expect((box.x, box.y, box.w, box.h), (.1, .1, .8, .2));
    expect((box.lines.single.text, box.lines.single.points), ('Oi', 32));
  });

  test('epub: capítulos na ordem, nome do sumário, entidades e HTML quebrado', () {
    final book = readEpub(
      _zip({
        'META-INF/container.xml': '<c><rootfile full-path="O/b.opf"/></c>',
        'O/b.opf':
            '<p><item id="n" href="t.ncx" media-type="application/x-dtbncx+xml"/><item id="a" href="a%20b.xhtml"/>'
            '<item id="c" href="c.xhtml"/><itemref idref="c"/><itemref idref="a"/></p>',
        'O/t.ncx': '<n><navPoint><navLabel><text>Um</text></navLabel><content src="a%20b.xhtml#x"/></navPoint></n>',
        'O/a b.xhtml': '<html><body><h1>T</h1><p>Olá&nbsp;<b>mundo</b>\n cruel</p></body></html>',
        'O/c.xhtml': '<html><body><p>sem fechar<br><p>fim</body>',
      }),
    );
    expect([for (final c in book) c.title], [null, 'Um']);
    expect([for (final b in book[0].blocks) b.paragraph!.text], ['sem fechar', 'fim']);
    expect([for (final b in book[1].blocks) b.paragraph!.text], ['T', 'Olá mundo cruel']);
  });

  test('doc: texto de um arquivo feito no Word; danificado falha sem travar', () {
    // Amostra do projeto Apache POI (licença Apache 2.0).
    final bytes = File('test/fixtures/SampleDoc.doc').readAsBytesSync();
    final text = [for (final p in readDoc(bytes)) p.text];
    expect(text.first, 'I am a test document');
    expect(text, contains('It’s Arial Black in 16 point'));
    for (var cut = 0; cut < bytes.length; cut += 997) {
      final broken = Uint8List.fromList(bytes)..fillRange(cut, (cut + 300).clamp(0, bytes.length), 0x5A);
      try {
        readDoc(broken);
      } on Object catch (e) {
        expect(e, anyOf(isA<FormatException>(), isA<RangeError>()));
      }
    }
  });

  test('raw: acha o JPEG da câmera, gira pela orientação e ignora os dados crus', () async {
    final jpeg = [0xFF, 0xD8, 0xFF, 0xC0, 0, 4, 0, 0, 0xFF, 0xDA, 0, 2], lossless = [...jpeg]..[3] = 0xC3;
    List<int> u16(int v) => [v & 255, v >> 8];
    List<int> u32(int v) => [...u16(v & 0xFFFF), ...u16(v >> 16)];
    List<int> tag(int id, int type, int v) => [...u16(id), ...u16(type), ...u32(1), ...u32(v)];
    final raw = [...lossless, ...List.filled(40, 0)]; // maior que o JPEG bom: seria o primeiro da fila
    const first = 8 + 2 + 4 * 12 + 4, second = first + 2 + 3 * 12 + 4;
    final bytes = [
      ...[0x49, 0x49, 42, 0], ...u32(8), //
      ...u16(4),
      ...tag(0x112, 3, 6),
      ...tag(0x14A, 4, first),
      ...tag(0x201, 4, second),
      ...tag(0x202, 4, 12),
      ...u32(0),
      ...u16(3), ...tag(0x103, 3, 7), ...tag(0x111, 4, second + 12), ...tag(0x117, 4, raw.length), ...u32(0),
      ...jpeg, ...raw,
    ];
    final dir = Directory.systemTemp.createTempSync('nexa_raw');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/a.cr2')..writeAsBytesSync(bytes);
    final (found, turns) = await rawPreview(file.path);
    expect(found, jpeg);
    expect(turns, 1);
  });
}
