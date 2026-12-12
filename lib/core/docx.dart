import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

// Leitura e escrita de .docx (Office Open XML) no essencial: parágrafos, títulos 1–3, negrito,
// itálico, sublinhado, tachado, alinhamento e listas. Tabelas, imagens e afins são detectados
// ([DocxDocument.lossy]) para a interface avisar e salvar como cópia em vez de sobrescrever.

class DocxRun {
  const DocxRun(this.text, {this.bold = false, this.italic = false, this.underline = false, this.strike = false});
  final String text;
  final bool bold, italic, underline, strike;
}

class DocxParagraph {
  const DocxParagraph(this.runs, {this.heading = 0, this.list, this.align});
  final List<DocxRun> runs;
  final int heading; // 0 = texto normal, 1–3 = título
  final String? list; // 'bullet' | 'ordered'
  final String? align; // 'center' | 'right' | 'justify'

  String get text => runs.map((r) => r.text).join();
}

class DocxDocument {
  const DocxDocument(this.paragraphs, {this.lossy = false});
  final List<DocxParagraph> paragraphs;
  final bool lossy; // tinha tabela/imagem/objeto que este editor não preserva
}

bool _on(XmlElement? e) {
  if (e == null) return false;
  final v = e.getAttribute('w:val')?.toLowerCase();
  return v == null || !(v == '0' || v == 'false' || v == 'none');
}

XmlElement? _child(XmlElement? e, String name) => e?.childElements.where((c) => c.localName == name).firstOrNull;

/// numId -> 'bullet' | 'ordered', lido do numbering.xml (nível 0).
Map<String, String> _numberingKinds(String? xml) {
  if (xml == null) return const {};
  final doc = XmlDocument.parse(xml);
  final abstractKind = <String, String>{};
  for (final a in doc.descendantElements.where((e) => e.localName == 'abstractNum')) {
    final lvl0 = a.childElements.where((e) => e.localName == 'lvl').firstOrNull;
    final fmt = _child(lvl0, 'numFmt')?.getAttribute('w:val');
    abstractKind[a.getAttribute('w:abstractNumId') ?? ''] = fmt == 'bullet' ? 'bullet' : 'ordered';
  }
  return {
    for (final n in doc.descendantElements.where((e) => e.localName == 'num'))
      n.getAttribute('w:numId') ?? '': abstractKind[_child(n, 'abstractNumId')?.getAttribute('w:val')] ?? 'bullet',
  };
}

int _headingOf(String? style) {
  if (style == null) return 0;
  final s = style.toLowerCase().replaceAll(' ', '');
  if (s == 'title' || s == 'título' || s == 'titulo') return 1;
  final m = RegExp(r'(heading|t[ií]tulo)([1-9])').firstMatch(s);
  if (m == null) return 0;
  return int.parse(m.group(2)!).clamp(1, 3);
}

DocxDocument readDocx(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  // document.xml de 200 MB descompactado é bomba, não documento.
  final declared = archive.fold<int>(0, (n, f) => n + f.size);
  if (declared > 200 << 20) throw const FormatException('Documento grande demais para abrir');
  String? entry(String name) {
    final f = archive.findFile(name);
    return f == null ? null : utf8.decode(f.content as List<int>, allowMalformed: true);
  }

  final docXml = entry('word/document.xml');
  if (docXml == null) throw const FormatException('Não é um documento do Word (.docx)');
  final kinds = _numberingKinds(entry('word/numbering.xml'));
  final body = XmlDocument.parse(docXml).descendantElements
      .firstWhere((e) => e.localName == 'body', orElse: () => throw const FormatException('Documento sem corpo'));
  const unsupported = {'tbl', 'drawing', 'pict', 'object', 'txbxContent', 'chart'};
  final lossy = body.descendantElements.any((e) => unsupported.contains(e.localName));

  final paragraphs = <DocxParagraph>[];
  for (final p in body.descendantElements.where((e) => e.localName == 'p')) {
    final pPr = _child(p, 'pPr');
    final numId = _child(_child(pPr, 'numPr'), 'numId')?.getAttribute('w:val');
    final jc = _child(pPr, 'jc')?.getAttribute('w:val');
    final runs = <DocxRun>[];
    for (final r in p.descendantElements.where((e) => e.localName == 'r')) {
      final rPr = _child(r, 'rPr');
      final text = StringBuffer();
      for (final c in r.childElements) {
        switch (c.localName) {
          case 't':
            text.write(c.innerText);
          case 'tab':
            text.write('\t');
          case 'br' || 'cr':
            text.write('\n');
        }
      }
      if (text.isEmpty) continue;
      runs.add(
        DocxRun(
          text.toString(),
          bold: _on(_child(rPr, 'b')),
          italic: _on(_child(rPr, 'i')),
          underline: _on(_child(rPr, 'u')),
          strike: _on(_child(rPr, 'strike')),
        ),
      );
    }
    paragraphs.add(
      DocxParagraph(
        runs,
        heading: _headingOf(_child(pPr, 'pStyle')?.getAttribute('w:val')),
        list: numId == null || numId == '0' ? null : (kinds[numId] ?? 'bullet'),
        align: switch (jc) {
          'center' => 'center',
          'right' || 'end' => 'right',
          'both' || 'distribute' => 'justify',
          _ => null,
        },
      ),
    );
  }
  return DocxDocument(paragraphs, lossy: lossy);
}

String _esc(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

String _runXml(DocxRun r) {
  final props = [
    if (r.bold) '<w:b/>',
    if (r.italic) '<w:i/>',
    if (r.underline) '<w:u w:val="single"/>',
    if (r.strike) '<w:strike/>',
  ].join();
  final parts = <String>[];
  final pieces = r.text.split('\t');
  for (var i = 0; i < pieces.length; i++) {
    if (i > 0) parts.add('<w:tab/>');
    if (pieces[i].isNotEmpty) parts.add('<w:t xml:space="preserve">${_esc(pieces[i])}</w:t>');
  }
  return '<w:r>${props.isEmpty ? '' : '<w:rPr>$props</w:rPr>'}${parts.join()}</w:r>';
}

String _paragraphXml(DocxParagraph p) {
  final pPr = [
    if (p.heading > 0)
      '<w:pStyle w:val="Heading${p.heading}"/>'
    else if (p.list != null)
      '<w:pStyle w:val="ListParagraph"/>',
    if (p.list != null) '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="${p.list == 'ordered' ? 2 : 1}"/></w:numPr>',
    if (p.align != null) '<w:jc w:val="${p.align == 'justify' ? 'both' : p.align}"/>',
  ].join();
  return '<w:p>${pPr.isEmpty ? '' : '<w:pPr>$pPr</w:pPr>'}${p.runs.map(_runXml).join()}</w:p>';
}

const _w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

String _styles() {
  String heading(int n, int halfPoints) =>
      '<w:style w:type="paragraph" w:styleId="Heading$n"><w:name w:val="heading $n"/><w:basedOn w:val="Normal"/>'
      '<w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before="240" w:after="120"/>'
      '<w:outlineLvl w:val="${n - 1}"/></w:pPr><w:rPr><w:b/><w:sz w:val="$halfPoints"/></w:rPr></w:style>';
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:styles xmlns:w="$_w">'
      '<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:cs="Calibri"/>'
      '<w:sz w:val="24"/><w:lang w:val="pt-BR"/></w:rPr></w:rPrDefault><w:pPrDefault><w:pPr>'
      '<w:spacing w:after="120" w:line="276" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>'
      '${heading(1, 40)}${heading(2, 32)}${heading(3, 28)}'
      '<w:style w:type="paragraph" w:styleId="ListParagraph"><w:name w:val="List Paragraph"/><w:basedOn w:val="Normal"/>'
      '<w:pPr><w:ind w:left="720"/></w:pPr></w:style></w:styles>';
}

String _numbering() {
  String abs(int id, String fmt, String text) =>
      '<w:abstractNum w:abstractNumId="$id"><w:multiLevelType w:val="singleLevel"/><w:lvl w:ilvl="0"><w:start w:val="1"/>'
      '<w:numFmt w:val="$fmt"/><w:lvlText w:val="${_esc(text)}"/><w:lvlJc w:val="left"/>'
      '<w:pPr><w:ind w:left="720" w:hanging="360"/></w:pPr></w:lvl></w:abstractNum>';
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:numbering xmlns:w="$_w">'
      '${abs(0, 'bullet', '•')}${abs(1, 'decimal', '%1.')}'
      '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num><w:num w:numId="2"><w:abstractNumId w:val="1"/></w:num>'
      '</w:numbering>';
}

/// Gera um .docx válido (abre no Word, LibreOffice, Google Docs) a partir de [doc].
Uint8List writeDocx(DocxDocument doc) {
  const rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const ct = 'application/vnd.openxmlformats-officedocument.wordprocessingml';
  final files = <String, String>{
    '[Content_Types].xml':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" ContentType="$ct.document.main+xml"/>'
        '<Override PartName="/word/styles.xml" ContentType="$ct.styles+xml"/>'
        '<Override PartName="/word/numbering.xml" ContentType="$ct.numbering+xml"/></Types>',
    '_rels/.rels':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="$rel/officeDocument" Target="word/document.xml"/></Relationships>',
    'word/_rels/document.xml.rels':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="$rel/styles" Target="styles.xml"/>'
        '<Relationship Id="rId2" Type="$rel/numbering" Target="numbering.xml"/></Relationships>',
    'word/document.xml':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:document xmlns:w="$_w"><w:body>'
        '${doc.paragraphs.map(_paragraphXml).join()}'
        '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="1417" w:right="1701" w:bottom="1417" w:left="1701" w:header="708" w:footer="708" w:gutter="0"/>'
        '</w:sectPr></w:body></w:document>',
    'word/styles.xml': _styles(),
    'word/numbering.xml': _numbering(),
  };
  final archive = Archive();
  for (final e in files.entries) {
    final data = utf8.encode(e.value);
    archive.addFile(ArchiveFile(e.key, data.length, data));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
