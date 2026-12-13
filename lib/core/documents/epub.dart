import 'dart:typed_data';

import 'package:xml/xml.dart';

import '../docx.dart' show DocxParagraph, DocxRun;
import 'zip_doc.dart';

/// Um parágrafo ou uma imagem, na ordem da leitura.
class BookBlock {
  const BookBlock.text(DocxParagraph this.paragraph) : image = null;
  const BookBlock.image(Uint8List this.image) : paragraph = null;
  final DocxParagraph? paragraph;
  final Uint8List? image;
}

class Chapter {
  const Chapter(this.title, this.blocks);
  final String? title; // null = sem nome no índice nem título no texto
  final List<BookBlock> blocks;
}

List<Chapter> readEpub(Uint8List bytes) {
  final zip = ZipDoc(bytes);
  final opf = zip.xml('META-INF/container.xml')?.rootElement.all('rootfile').firstOrNull?.getAttribute('full-path');
  final book = opf == null ? null : zip.xml(opf)?.rootElement;
  if (opf == null || book == null) throw const FormatException('não é um livro EPUB');
  // Fontes embaralhadas também aparecem aqui; só texto cifrado impede a leitura.
  final locked = zip.xml('META-INF/encryption.xml')?.rootElement.all('CipherReference') ?? const <XmlElement>[];
  if (locked.any((c) => RegExp(r'\.x?html?$').hasMatch(c.getAttribute('URI') ?? ''))) {
    throw const FormatException('livro protegido (DRM)');
  }
  String full(String href) => ZipDoc.resolve(opf, _decode(href.split('#').first));
  final items = {for (final i in book.all('item')) i.getAttribute('id') ?? '': i};
  final titles = _titles(zip, items.values, full);
  final out = <Chapter>[], seen = <String>{};
  for (final ref in book.all('itemref')) {
    final href = items[ref.getAttribute('idref')]?.getAttribute('href');
    if (href == null) continue;
    final path = full(href);
    final source = seen.add(path) ? zip.text(path) : null;
    if (source == null) continue;
    final blocks = _Html(zip, path).read(source);
    if (blocks.isEmpty) continue;
    final heading = blocks.map((b) => b.paragraph).where((p) => p != null && p.heading > 0).firstOrNull;
    out.add(Chapter(titles[path] ?? heading?.text.replaceAll('\n', ' '), blocks));
  }
  if (out.isEmpty) throw const FormatException('livro sem texto');
  return out;
}

String _decode(String s) {
  try {
    return Uri.decodeComponent(s);
  } on Object {
    return s; // "100%.xhtml": não era codificado
  }
}

/// Nomes do sumário: nav.xhtml (EPUB 3) ou toc.ncx (EPUB 2).
Map<String, String> _titles(ZipDoc zip, Iterable<XmlElement> items, String Function(String) full) {
  final out = <String, String>{};
  for (final i in items) {
    final nav = (i.getAttribute('properties') ?? '').split(' ').contains('nav');
    if (!nav && i.getAttribute('media-type') != 'application/x-dtbncx+xml') continue;
    final path = full(i.getAttribute('href') ?? '');
    final root = _parse(zip.text(path) ?? '')?.rootElement;
    if (root == null) continue;
    void add(String? href, String? label) {
      final text = label?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
      if (href == null || text.isEmpty) return;
      out.putIfAbsent(ZipDoc.resolve(path, _decode(href.split('#').first)), () => text);
    }

    for (final a in root.all('a')) {
      add(a.getAttribute('href'), a.innerText);
    }
    for (final p in root.all('navPoint')) {
      add(p.child('content')?.getAttribute('src'), p.child('navLabel')?.innerText);
    }
  }
  return out;
}

XmlDocument? _parse(String source) {
  if (source.length > ZipDoc.maxTree) throw const FormatException('capítulo grande demais');
  try {
    return XmlDocument.parse(source, entityMapping: const XmlDefaultEntityMapping.html5());
  } on XmlException {
    return null;
  }
}

class _Html {
  _Html(this.zip, this.path);
  final ZipDoc zip;
  final String path;
  final _out = <BookBlock>[];
  var _runs = <DocxRun>[];

  static const _blocks = {
    'p',
    'div',
    'section',
    'article',
    'blockquote',
    'li',
    'dt',
    'dd',
    'tr',
    'figure',
    'figcaption',
    'pre',
    'hr',
    'ul', //
    'ol', 'table', 'header', 'footer', 'aside', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'body',
  };

  List<BookBlock> read(String source) {
    final body = _parse(source)?.rootElement.all('body').firstOrNull;
    if (body != null) {
      _walk(body, bold: false, italic: false, heading: 0, list: null);
      _flush(0, null);
      return _out;
    }
    // HTML malformado: pelo menos o texto.
    final plain = source
        .replaceAll(RegExp(r'<(script|style|head)\b.*?</\1>', dotAll: true, caseSensitive: false), '')
        .replaceAll(RegExp(r'</(p|div|h\d|li|tr)>|<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp('<[^>]*>'), '');
    return [
      for (final l in plain.split('\n'))
        if (l.trim().isNotEmpty) BookBlock.text(DocxParagraph([DocxRun(l.trim())])),
    ];
  }

  void _flush(int heading, String? list) {
    if (_runs.any((r) => r.text.trim().isNotEmpty)) {
      _out.add(BookBlock.text(DocxParagraph(_runs, heading: heading, list: list)));
    }
    _runs = [];
  }

  void _walk(XmlElement e, {required bool bold, required bool italic, required int heading, required String? list}) {
    for (final n in e.children) {
      if (n is XmlText || n is XmlCDATA) {
        final t = (n.value ?? '').replaceAll(RegExp(r'[ \t\r\n]+'), ' ');
        final glued = _runs.isEmpty || _runs.last.text.endsWith(' ') || _runs.last.text.endsWith('\n');
        final text = glued ? t.trimLeft() : t;
        if (text.isNotEmpty) _runs.add(DocxRun(text, bold: bold, italic: italic));
      } else if (n is XmlElement) {
        _element(n, bold: bold, italic: italic, heading: heading, list: list);
      }
    }
  }

  void _element(XmlElement n, {required bool bold, required bool italic, required int heading, required String? list}) {
    final tag = n.localName.toLowerCase();
    switch (tag) {
      case 'script' || 'style':
        return;
      case 'br':
        _runs.add(const DocxRun('\n'));
        return;
      case 'img' || 'image':
        final src = n.getAttribute('src') ?? n.attributes.where((a) => a.localName == 'href').firstOrNull?.value;
        final data = src == null ? null : zip.bytes(ZipDoc.resolve(path, _decode(src)));
        if (data == null || src!.toLowerCase().endsWith('.svg')) return;
        _flush(heading, list);
        _out.add(BookBlock.image(data));
        return;
    }
    final block = _blocks.contains(tag);
    final level = RegExp(r'^h([1-6])$').firstMatch(tag);
    final h = level == null ? heading : int.parse(level[1]!).clamp(1, 3);
    final item = tag == 'li' ? 'bullet' : list;
    if (block) _flush(heading, list);
    _walk(
      n,
      bold: bold || tag == 'b' || tag == 'strong' || tag == 'th',
      italic: italic || tag == 'i' || tag == 'em' || tag == 'cite',
      heading: h,
      list: item,
    );
    if (tag == 'td' || tag == 'th') _runs.add(const DocxRun('   '));
    if (block) _flush(h, item);
  }
}
