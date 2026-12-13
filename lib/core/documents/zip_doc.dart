import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Documento que é um ZIP com XML dentro (xlsx, pptx, epub).
class ZipDoc {
  ZipDoc(Uint8List bytes) : _zip = ZipDecoder().decodeBytes(bytes);
  final Archive _zip;

  static const _maxEntry = 100 << 20; // uma parte maior que isso é bomba, não documento

  Uint8List? bytes(String name) {
    final f = _zip.findFile(name);
    if (f == null) return null;
    if (f.size > _maxEntry) throw const FormatException('parte grande demais');
    return f.readBytes();
  }

  String? text(String name) {
    final b = bytes(name);
    return b == null ? null : utf8.decode(b, allowMalformed: true);
  }

  XmlDocument? xml(String name) {
    final t = text(name);
    return t == null ? null : XmlDocument.parse(t);
  }

  /// Relações de uma parte (id -> caminho no ZIP), de "pasta/_rels/arquivo.rels".
  Map<String, String> rels(String part) {
    final cut = part.lastIndexOf('/') + 1;
    final doc = xml('${part.substring(0, cut)}_rels/${part.substring(cut)}.rels');
    return {
      if (doc != null)
        for (final r in doc.rootElement.all('Relationship'))
          if (r.getAttribute('TargetMode') != 'External')
            r.getAttribute('Id') ?? '': resolve(part, r.getAttribute('Target') ?? ''),
    };
  }

  /// [target] visto de dentro de [part], sem sair da raiz do ZIP.
  static String resolve(String part, String target) {
    final out = target.startsWith('/') ? <String>[] : (part.split('/')..removeLast());
    for (final s in target.split('/')) {
      if (s.isEmpty || s == '.') continue;
      if (s != '..') {
        out.add(s);
      } else if (out.isNotEmpty) {
        out.removeLast();
      }
    }
    return out.join('/');
  }
}

extension XmlLocal on XmlElement {
  /// Primeiro filho com esse nome, sem importar o prefixo.
  XmlElement? child(String name) => childElements.where((e) => e.localName == name).firstOrNull;
  Iterable<XmlElement> all(String name) => descendantElements.where((e) => e.localName == name);

  /// Atributo de relação ("r:id", "r:embed"), com qualquer prefixo.
  String? rel(String name) => attributes.where((a) => a.name.prefix != null && a.localName == name).firstOrNull?.value;
}
