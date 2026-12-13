import 'dart:convert';
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Documento que é um ZIP com XML dentro (xlsx, pptx, epub).
///
/// Nada é descompactado ao abrir, e o limite vale para o que sai de verdade: o tamanho declarado no ZIP pode mentir.
class ZipDoc {
  ZipDoc(Uint8List bytes, {this.maxTotal = 300 << 20}) {
    final dir = ZipDirectory()..read(InputMemoryStream(bytes));
    for (final h in dir.fileHeaders) {
      if (h.file case final file?) _files[h.filename] = file;
    }
  }

  final int maxTotal; // soma de tudo o que foi descompactado deste documento
  final _files = <String, ZipFile>{};
  final _read = <String, Uint8List>{}; // uma parte usada mil vezes é aberta e contada uma só
  var _total = 0;

  Uint8List? bytes(String name) {
    final f = _files[name];
    return f == null ? null : _read[name] ??= _inflate(f);
  }

  Uint8List _inflate(ZipFile f) {
    final out = BytesBuilder(copy: false);
    void add(List<int> chunk) {
      _total += chunk.length;
      if (_total > maxTotal) throw const FormatException('documento grande demais');
      out.add(chunk);
    }

    final packed = f.getStream(decompress: false).toUint8List();
    switch (f.compressionMethod) {
      case CompressionType.none:
        add(packed);
      case CompressionType.deflate:
        io.ZLibDecoder(raw: true).startChunkedConversion(_Chunks(add))
          ..add(packed)
          ..close();
      default:
        throw const FormatException('compactação não usada em documentos');
    }
    return out.takeBytes();
  }

  String? text(String name) {
    final b = bytes(name);
    return b == null ? null : utf8.decode(b, allowMalformed: true);
  }

  /// A árvore ocupa muitas vezes o tamanho do texto: por isso um limite bem menor que o do documento.
  static const maxTree = 32 << 20;

  XmlDocument? xml(String name) {
    final t = text(name);
    if (t != null && t.length > maxTree) throw const FormatException('parte grande demais');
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

class _Chunks implements Sink<List<int>> {
  _Chunks(this._add);
  final void Function(List<int>) _add;

  @override
  void add(List<int> data) => _add(data);

  @override
  void close() {}
}
