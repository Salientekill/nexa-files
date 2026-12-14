import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Impressão digital do conteúdo, para achar cópias. São as rodadas do XXH64 em quatro trilhas de 64 bits, guardadas
/// inteiras: dezenas de vezes mais rápida que SHA-256 em Dart. Não é criptográfica: serve para comparar arquivos da
/// própria pessoa (e a limpeza só manda cópias para a lixeira), não para conferir downloads.
class ContentHash {
  static const _p1 = 0x9E3779B185EBCA87, _p2 = 0xC2B2AE3D27D4EB4F;

  int _a = _p1 + _p2, _b = _p2, _c = 0, _d = -_p1;

  /// [bytes] bytes de [block], que começa alinhado. Só o último bloco pode não ser múltiplo de 32: o resto do
  /// bloco é zerado aqui.
  void add(Uint8List block, int bytes) {
    final end = (bytes + 31) & ~31;
    block.fillRange(bytes, end, 0);
    final w = Int64List.view(block.buffer, block.offsetInBytes, end >> 3);
    var a = _a, b = _b, c = _c, d = _d;
    for (var i = 0; i < w.length; i += 4) {
      a = _round(a, w[i]);
      b = _round(b, w[i + 1]);
      c = _round(c, w[i + 2]);
      d = _round(d, w[i + 3]);
    }
    _a = a;
    _b = b;
    _c = c;
    _d = d;
  }

  static int _round(int acc, int word) {
    final x = acc + word * _p2;
    return ((x << 31) | (x >>> 33)) * _p1;
  }

  String get hex => [
    for (final v in [_a, _b, _c, _d]) _hex(v),
  ].join();

  static String _hex(int v) =>
      (v >>> 32).toRadixString(16).padLeft(8, '0') + (v & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0');
}

/// Até aqui a primeira leitura já cobre o arquivo inteiro.
const edgesCover = 2 * _edge;
const _edge = 16 * 1024;

final _buffer = Uint8List(1 << 20); // um por isolate

/// Hash do começo e do fim de um arquivo de [size] bytes (do arquivo todo, se couber em [edgesCover]). O fim separa
/// vídeos e fotos do mesmo aparelho, que começam iguais.
String edgesHash(String path, int size) => _read(path, (raf) {
  final hash = ContentHash();
  if (size <= edgesCover) {
    _feed(hash, raf, size);
  } else {
    _feed(hash, raf, _edge);
    raf.setPositionSync(size - _edge);
    _feed(hash, raf, _edge);
  }
  return hash.hex;
});

/// Hash do conteúdo inteiro.
String fullHash(String path, int size) => _read(path, (raf) {
  final hash = ContentHash();
  _feed(hash, raf, size);
  return hash.hex;
});

String _read(String path, String Function(RandomAccessFile raf) work) {
  final raf = File(path).openSync();
  try {
    return work(raf);
  } finally {
    raf.closeSync();
  }
}

void _feed(ContentHash hash, RandomAccessFile raf, int bytes) {
  var left = bytes;
  while (left > 0) {
    final want = min(_buffer.length, left);
    var have = 0;
    // Uma leitura pode vir pela metade: o bloco precisa estar cheio para o hash não depender disso.
    while (have < want) {
      final n = raf.readIntoSync(_buffer, have, want);
      if (n <= 0) throw FileSystemException('Arquivo menor que o esperado', raf.path);
      have += n;
    }
    hash.add(_buffer, want);
    left -= want;
  }
}
