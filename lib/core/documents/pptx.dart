import 'dart:typed_data';

import 'package:xml/xml.dart';

import 'zip_doc.dart';

class SlideLine {
  const SlideLine(this.text, {required this.points, this.bold = false, this.align, this.bullet = false});
  final String text;
  final double points; // tamanho da letra, em pontos do slide
  final bool bold, bullet;
  final String? align; // 'ctr' | 'r'
}

/// Caixa de texto ou imagem; posição e tamanho em fração do slide.
class SlideBox {
  const SlideBox(this.x, this.y, this.w, this.h, {this.lines = const [], this.image});
  final double x, y, w, h;
  final List<SlideLine> lines;
  final Uint8List? image;
}

class Deck {
  const Deck(this.slides, this.aspect, this.widthPoints);
  final List<List<SlideBox>> slides;
  final double aspect, widthPoints;
}

/// Textos, tabelas e imagens de cada slide no lugar certo. Cores, gráficos e animações ficam de fora.
Deck readPptx(Uint8List bytes) {
  final zip = ZipDoc(bytes);
  const main = 'ppt/presentation.xml';
  final deck = zip.xml(main)?.rootElement;
  if (deck == null) throw const FormatException('não é uma apresentação do PowerPoint');
  final size = deck.child('sldSz');
  final cx = double.tryParse(size?.getAttribute('cx') ?? '') ?? 9144000;
  final cy = double.tryParse(size?.getAttribute('cy') ?? '') ?? 6858000;
  if (cx <= 0 || cy <= 0) throw const FormatException('slide sem tamanho');
  final rels = zip.rels(main);
  final slides = [
    for (final s in deck.all('sldId'))
      if (rels[s.rel('id')] case final part?) _Slide(zip, part, cx, cy).read(),
  ];
  return Deck(slides, cx / cy, cx / 12700);
}

typedef _Rect = (double x, double y, double w, double h);

class _Slide {
  _Slide(this.zip, this.part, this.cx, this.cy) : rels = zip.rels(part) {
    final layout = rels.values.where((r) => r.contains('slideLayouts/')).firstOrNull;
    if (layout == null) return;
    final master = zip.rels(layout).values.where((r) => r.contains('slideMasters/')).firstOrNull;
    _models = [
      for (final m in [layout, ?master]) ?zip.xml(m)?.rootElement,
    ];
  }
  final ZipDoc zip;
  final String part;
  final double cx, cy;
  final Map<String, String> rels;
  List<XmlElement> _models = const []; // layout e mestre: dão a posição do que o slide não define
  final _out = <SlideBox>[];

  static final _pictures = RegExp(r'\.(png|jpe?g|gif|bmp|webp)$', caseSensitive: false);

  List<SlideBox> read() {
    final tree = zip.xml(part)?.rootElement.all('spTree').firstOrNull;
    if (tree != null) _walk(tree, (r) => r);
    return _out;
  }

  void _walk(XmlElement tree, _Rect Function(_Rect) place) {
    for (final e in tree.childElements) {
      switch (e.localName) {
        case 'grpSp':
          _walk(e, _group(e.child('grpSpPr')?.child('xfrm'), place));
        case 'sp':
          _shape(e, place);
        case 'pic':
          final target = rels[e.all('blip').firstOrNull?.rel('embed')];
          // EMF/WMF são desenhos do Windows que o Flutter não abre.
          if (target == null || !_pictures.hasMatch(target)) continue;
          _add(_rect(e.child('spPr')?.child('xfrm')), place, image: zip.bytes(target));
        case 'graphicFrame':
          _add(
            _rect(e.child('xfrm')),
            place,
            lines: [
              for (final row in e.all('tr'))
                SlideLine(row.all('tc').map((c) => c.all('t').map((t) => t.innerText).join()).join('   '), points: 14),
            ],
          );
      }
    }
  }

  /// Itens de um grupo usam as medidas internas dele.
  static _Rect Function(_Rect) _group(XmlElement? x, _Rect Function(_Rect) place) {
    final outer = _rect(x), inner = _rect(x, 'chOff', 'chExt');
    if (outer == null || inner == null || inner.$3 == 0 || inner.$4 == 0) return place;
    final sx = outer.$3 / inner.$3, sy = outer.$4 / inner.$4;
    return (r) => place((outer.$1 + (r.$1 - inner.$1) * sx, outer.$2 + (r.$2 - inner.$2) * sy, r.$3 * sx, r.$4 * sy));
  }

  void _shape(XmlElement e, _Rect Function(_Rect) place) {
    final ph = e.child('nvSpPr')?.all('ph').firstOrNull;
    final type = ph == null ? null : ph.getAttribute('type') ?? 'body';
    if (type == 'sldNum' || type == 'dt' || type == 'ftr') return;
    final title = type == 'title' || type == 'ctrTitle';
    final size = title ? 40.0 : (ph == null ? 18.0 : 24.0);
    _add(
      _rect(e.child('spPr')?.child('xfrm')) ?? _inherited(ph, type),
      place,
      lines: _lines(e.child('txBody'), size, bold: title, bullets: type == 'body' || type == 'obj'),
    );
  }

  void _add(_Rect? r, _Rect Function(_Rect) place, {List<SlideLine> lines = const [], Uint8List? image}) {
    if (image == null && lines.every((l) => l.text.trim().isEmpty)) return;
    final (x, y, w, h) = r == null ? (cx * .05, cy * .3, cx * .9, cy * .6) : place(r);
    if (w <= 0 || h <= 0) return;
    _out.add(SlideBox(x / cx, y / cy, w / cx, h / cy, lines: lines, image: image));
  }

  _Rect? _inherited(XmlElement? ph, String? type) {
    if (ph == null) return null;
    final idx = ph.getAttribute('idx');
    final wanted = {type, if (type == 'ctrTitle') 'title', if (type == 'subTitle' || type == 'obj') 'body'};
    for (final m in _models) {
      final shapes = [
        for (final s in m.all('sp'))
          if (s.child('nvSpPr')?.all('ph').firstOrNull case final p?) (s, p),
      ];
      final match =
          shapes.where((s) => idx != null && s.$2.getAttribute('idx') == idx).firstOrNull ??
          shapes.where((s) => wanted.contains(s.$2.getAttribute('type') ?? 'body')).firstOrNull;
      final r = _rect(match?.$1.child('spPr')?.child('xfrm'));
      if (r != null) return r;
    }
    return null;
  }

  static _Rect? _rect(XmlElement? xfrm, [String off = 'off', String ext = 'ext']) {
    final o = xfrm?.child(off), s = xfrm?.child(ext);
    double? n(XmlElement? e, String a) => double.tryParse(e?.getAttribute(a) ?? '');
    final x = n(o, 'x'), y = n(o, 'y'), w = n(s, 'cx'), h = n(s, 'cy');
    return x == null || y == null || w == null || h == null ? null : (x, y, w, h);
  }

  static List<SlideLine> _lines(XmlElement? body, double size, {required bool bold, required bool bullets}) => [
    for (final p in body?.childElements.where((e) => e.localName == 'p') ?? const <XmlElement>[])
      _line(p, size, bold: bold, bullets: bullets),
  ];

  static SlideLine _line(XmlElement p, double size, {required bool bold, required bool bullets}) {
    final text = p.childElements.map((r) => r.localName == 'br' ? '\n' : (r.child('t')?.innerText ?? '')).join();
    final props = [for (final r in p.childElements) ?r.child('rPr')];
    final points = props.map((r) => double.tryParse(r.getAttribute('sz') ?? '')).nonNulls.firstOrNull;
    final pPr = p.child('pPr');
    return SlideLine(
      text,
      points: points == null ? size : points / 100,
      bold: bold || props.any((r) => r.getAttribute('b') == '1'),
      align: pPr?.getAttribute('algn'),
      bullet: text.trim().isNotEmpty && pPr?.child('buNone') == null && (bullets || pPr?.child('buChar') != null),
    );
  }
}
