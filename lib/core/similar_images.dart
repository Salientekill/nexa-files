import 'dart:io';

import 'package:image/image.dart' as img;

import 'file_memo.dart';
import 'analysis.dart';
import 'file_kinds.dart';
import 'jobs.dart';

/// Imagens semelhantes por hash perceptual (dHash 64 bits). Roda num isolate ([Job]); I/O síncrono.

/// Limites da varredura: decodificar em Dart puro é caro, então a busca para no que couber.
const similarMaxImages = 3000;
const similarBudget = Duration(minutes: 2);
const _maxFileBytes = 30 * 1024 * 1024;

/// Bits diferentes (de 64) até onde duas imagens contam como "semelhantes".
const similarMaxDistance = 6;

/// dHash: reduz a 9x8 em tons de cinza e marca, por linha, se cada pixel é mais claro que o vizinho.
int dHash(img.Image src) {
  final small = img.copyResize(src, width: 9, height: 8, interpolation: img.Interpolation.average);
  var hash = 0;
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      final left = small.getPixel(x, y).luminanceNormalized, right = small.getPixel(x + 1, y).luminanceNormalized;
      hash = (hash << 1) | (left > right ? 1 : 0);
    }
  }
  return hash;
}

/// Bits diferentes entre dois hashes.
int hammingDistance(int a, int b) {
  var x = a ^ b, n = 0;
  while (x != 0) {
    x &= x - 1; // apaga o bit 1 mais baixo (vale também com o bit de sinal)
    n++;
  }
  return n;
}

/// Índices agrupados por proximidade (união transitiva de pares a até [maxDistance] bits); só grupos
/// com 2 ou mais. O(n²): [similarMaxImages] mantém isso em poucos milhões de comparações.
List<List<int>> groupSimilar(List<int> hashes, {int maxDistance = similarMaxDistance}) {
  final parent = List<int>.generate(hashes.length, (i) => i);
  int root(int i) {
    while (parent[i] != i) {
      i = parent[i] = parent[parent[i]];
    }
    return i;
  }

  for (var i = 0; i < hashes.length; i++) {
    for (var j = i + 1; j < hashes.length; j++) {
      if (hammingDistance(hashes[i], hashes[j]) <= maxDistance) parent[root(j)] = root(i);
    }
  }
  final groups = <int, List<int>>{};
  for (var i = 0; i < hashes.length; i++) {
    (groups[root(i)] ??= []).add(i);
  }
  return [
    for (final g in groups.values)
      if (g.length > 1) g,
  ];
}

img.Image? _decode(String path) {
  final bytes = File(path).readAsBytesSync();
  final ext = extensionOf(path);
  // JPEG decodifica já reduzido (DCT 1/8): bem mais rápido e com pouca memória.
  return ext == 'jpg' || ext == 'jpeg' ? img.decodeJpg(bytes, scale: 8) : img.decodeImage(bytes);
}

/// Grupos de imagens parecidas entre [images] (as primeiras [maxImages], dentro de [budget]); maiores
/// grupos (em bytes) primeiro. [AnalysisItem.group] numera os grupos e [AnalysisItem.count] é o tamanho.
List<AnalysisItem> findSimilarImages(
  List<AnalysisItem> images,
  Report report, {
  int maxImages = similarMaxImages,
  Duration budget = similarBudget,
  String? memoDir,
}) {
  final memo = FileMemo.open(memoDir, 'similar');
  final watch = Stopwatch()..start();
  final hashed = <AnalysisItem>[], hashes = <int>[];
  for (final i in images.take(maxImages)) {
    if (watch.elapsed > budget) break;
    if (i.size <= 0 || i.size > _maxFileBytes) continue;
    try {
      // Texto: o hash usa os 64 bits. '' = formato que o decodificador não aceita.
      final hash = memo.of(i.path, () {
        final decoded = _decode(i.path);
        return decoded == null ? '' : '${dHash(decoded)}';
      });
      if (hash.isEmpty) continue;
      hashes.add(int.parse(hash));
      hashed.add(i);
    } on Object {
      continue; // arquivo ilegível ou formato que o decodificador não aceita
    }
    report(hashed.length);
  }
  memo.save();
  final groups = [
    for (final g in groupSimilar(hashes)) [for (final k in g) hashed[k]],
  ];
  int bytes(List<AnalysisItem> g) => g.fold(0, (s, i) => s + i.size);
  groups.sort((a, b) => bytes(b).compareTo(bytes(a)));
  return [
    for (final (n, g) in groups.indexed)
      for (final i in g) AnalysisItem(path: i.path, size: i.size, modified: i.modified, group: n + 1, count: g.length),
  ];
}
