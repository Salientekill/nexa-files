import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'analysis.dart';

import 'file_memo.dart';
import 'jobs.dart';

/// Imagens semelhantes por hash perceptual (dHash 64 bits).
///
/// Quem abre as fotos é o decodificador nativo do Flutter, que já as entrega pequenas e trabalha em threads próprias:
/// umas 10 vezes mais rápido que em Dart. Ele só aceita pedidos do isolate da interface; o resto (disco, memória e
/// comparação) roda fora dele.

const _atOnce = 4; // fotos abertas ao mesmo tempo
const _maxFileBytes = 60 * 1024 * 1024;

/// Só JPEG é reduzido já ao abrir; nos outros formatos a imagem inteira passa pela memória.
const _maxPixels = 40 * 1000 * 1000;
const _maxJpegPixels = 250 * 1000 * 1000; // os celulares chegam a 200 MP

/// Bits diferentes (de 64) até onde duas imagens contam como "semelhantes".
const similarMaxDistance = 6;

const _gridW = 9, _gridH = 8, _cell = 4;

/// Diferença (2 tons de 255) que ainda conta como "igual": o ruído do JPEG não pode decidir as áreas lisas.
const _noise = 2 * 1000 * _cell * _cell;

/// dHash de [rgba] (36x32 pontos): média em 9x8 tons de cinza e, por linha, se cada célula é mais clara que a vizinha.
int dHash(Uint8List rgba) {
  final light = List.filled(_gridW * _gridH, 0);
  for (var y = 0; y < _gridH * _cell; y++) {
    for (var x = 0; x < _gridW * _cell; x++) {
      final p = (y * _gridW * _cell + x) * 4;
      light[(y ~/ _cell) * _gridW + x ~/ _cell] += 299 * rgba[p] + 587 * rgba[p + 1] + 114 * rgba[p + 2];
    }
  }
  var hash = 0;
  for (var y = 0; y < _gridH; y++) {
    for (var x = 0; x < _gridW - 1; x++) {
      hash = (hash << 1) | (light[y * _gridW + x] > light[y * _gridW + x + 1] + _noise ? 1 : 0);
    }
  }
  return hash;
}

/// Bits diferentes entre dois hashes.
int hammingDistance(int a, int b) {
  var x = a ^ b;
  x -= (x >>> 1) & 0x5555555555555555;
  x = (x & 0x3333333333333333) + ((x >>> 2) & 0x3333333333333333);
  x = (x + (x >>> 4)) & 0x0F0F0F0F0F0F0F0F;
  return (x * 0x0101010101010101) >>> 56;
}

/// Índices agrupados por proximidade: todos de um grupo estão a até [maxDistance] bits do primeiro dele. Sem isso, uma
/// corrente A~B~C juntaria fotos diferentes. Só grupos com 2 ou mais.
///
/// Só se compara quem quase divide uma faixa (veja abaixo), em vez de todos com todos.
/// Acima disto, uma gaveta não é comparada todos com todos (veja abaixo).
const _exactBucket = 200;

List<List<int>> groupSimilar(List<int> hashes, {int maxDistance = similarMaxDistance}) {
  final parent = List<int>.generate(hashes.length, (i) => i);
  int root(int i) {
    while (parent[i] != i) {
      i = parent[i] = parent[parent[i]];
    }
    return i;
  }

  // Iguais primeiro: cada hash entra uma vez só na comparação.
  final first = <int, int>{};
  for (var i = 0; i < hashes.length; i++) {
    parent[i] = first.putIfAbsent(hashes[i], () => i);
  }
  // 4 faixas de 16 bits: a até 7 bits, alguma faixa difere em no máximo 1 bit. Cada foto só procura nas gavetas da sua
  // faixa e das 16 vizinhas de 1 bit, e entra depois de procurar (cada par é visto uma vez).
  assert(maxDistance <= 7);
  final buckets = List.generate(4, (_) => List<List<int>?>.filled(1 << 16, null));
  for (final i in first.values) {
    final a = hashes[i];
    var matched = false;
    for (var b = 0; b < 4; b++) {
      final v = (a >>> (16 * b)) & 0xFFFF, table = buckets[b];
      for (var k = -1; k < 16; k++) {
        final bucket = table[k < 0 ? v : v ^ (1 << k)];
        if (bucket == null) continue;
        for (final j in bucket) {
          if (hammingDistance(a, hashes[j]) <= maxDistance) {
            parent[root(i)] = root(j);
            matched = true;
          }
        }
      }
    }
    for (var b = 0; b < 4; b++) {
      final table = buckets[b], v = (a >>> (16 * b)) & 0xFFFF;
      final bucket = table[v] ??= [];
      // shortcut: gaveta enorme (fotos escuras ou lisas) só recebe quem não achou par; quem achou já é representado
      // pelo par. Pode separar em dois um grupo que a comparação completa juntaria.
      if (!matched || bucket.length < _exactBucket) bucket.add(i);
    }
  }
  final groups = <int, List<int>>{};
  for (var i = 0; i < hashes.length; i++) {
    (groups[root(i)] ??= []).add(i);
  }
  final out = <List<int>>[];
  for (var left in groups.values) {
    while (left.length > 1) {
      final near = <int>[], far = <int>[];
      for (final i in left) {
        (hammingDistance(hashes[left.first], hashes[i]) <= maxDistance ? near : far).add(i);
      }
      if (near.length > 1) out.add(near);
      left = far;
    }
  }
  return out;
}

/// Pelo conteúdo: um PNG gigante com nome de .jpg não pode escapar do limite.
Future<bool> _isJpeg(String path) async {
  final raf = await File(path).open();
  try {
    final head = await raf.read(3);
    return head.length == 3 && head[0] == 0xFF && head[1] == 0xD8 && head[2] == 0xFF;
  } finally {
    await raf.close();
  }
}

Future<int?> _hashOf(String path) async {
  final buffer = await ui.ImmutableBuffer.fromFilePath(path);
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  ui.Image? image;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    if (descriptor.width * descriptor.height > (await _isJpeg(path) ? _maxJpegPixels : _maxPixels)) return null;
    codec = await descriptor.instantiateCodec(targetWidth: _gridW * _cell, targetHeight: _gridH * _cell);
    image = (await codec.getNextFrame()).image;
    final rgba = await image.toByteData();
    return rgba == null ? null : dHash(rgba.buffer.asUint8List());
  } finally {
    image?.dispose();
    codec?.dispose();
    descriptor?.dispose();
    buffer.dispose();
  }
}

typedef _Photo = ({AnalysisItem item, int modified, int? hash});

/// Com o hash de quem já foi vista antes. As que o aparelho não abre (guardadas sem hash) ficam de fora até o arquivo
/// mudar. Tamanho e data vêm do índice, que acompanha o disco: consultar o disco foto a foto levaria segundos num
/// celular com 300 mil. Arquivo que sumiu falha ao abrir e não entra.
List<_Photo> _prepare(List<AnalysisItem> images, String? memoDir) {
  final memo = FileMemo.open(memoDir, 'similar');
  final out = <_Photo>[];
  for (final i in images) {
    if (i.size <= 0 || i.size > _maxFileBytes) continue;
    final ms = i.modified?.millisecondsSinceEpoch ?? File(i.path).statSync().modified.millisecondsSinceEpoch;
    switch (memo.entry(i.path)) {
      case (final size, final modified, final Object? h) when size == i.size && modified == ms:
        if (h is int) out.add((item: i, modified: ms, hash: h));
      case _:
        out.add((item: i, modified: ms, hash: null));
    }
  }
  return out;
}

void _remember(List<_Photo> photos, String? memoDir) =>
    FileMemo.append(memoDir, 'similar', [for (final p in photos) (p.item.path, (p.item.size, p.modified, p.hash))]);

int _oldestFirst(AnalysisItem a, AnalysisItem b) {
  final byDate = (a.modified ?? DateTime(0)).compareTo(b.modified ?? DateTime(0));
  return byDate != 0 ? byDate : a.path.compareTo(b.path);
}

/// Grupos de fotos parecidas; maiores grupos (em bytes) primeiro.
List<AnalysisItem> _grouped(List<(AnalysisItem, int)> photos) {
  final groups = [
    for (final g in groupSimilar([for (final (_, h) in photos) h]))
      [for (final k in g) photos[k].$1]..sort(_oldestFirst),
  ];
  int bytes(List<AnalysisItem> g) => g.fold(0, (s, i) => s + i.size);
  groups.sort((a, b) => bytes(b).compareTo(bytes(a)));
  return [
    for (final (n, g) in groups.indexed)
      for (final i in g) AnalysisItem(path: i.path, size: i.size, modified: i.modified, group: n + 1, count: g.length),
  ];
}

/// Grupos de imagens parecidas entre as de [images]. [AnalysisItem.group] numera os grupos e [AnalysisItem.count] é o
/// tamanho. [memoDir]: onde guardar os hashes, para a próxima vez só abrir as fotos novas.
Job<List<AnalysisItem>> similarImagesJob(Job<List<AnalysisItem>> images, {OnStage? onStage, String? memoDir}) {
  var cancelled = false;
  return Job.wrap(
    _find(images, onStage, memoDir, () => cancelled),
    onCancel: () {
      cancelled = true;
      images.cancel();
    },
  );
}

Future<List<AnalysisItem>> _find(
  Job<List<AnalysisItem>> images,
  OnStage? onStage,
  String? memoDir,
  bool Function() cancelled,
) async {
  final list = await images.result;
  final photos = await Isolate.run(_preparing(list, memoDir));
  final todo = [
    for (final (i, p) in photos.indexed)
      if (p.hash == null) i,
  ];
  var next = 0, done = photos.length - todo.length;
  var news = <_Photo>[];
  var saving = Future<void>.value();
  var last = DateTime(0);

  void progress() {
    final now = DateTime.now();
    if (done < photos.length && now.difference(last).inMilliseconds < 150) return;
    last = now;
    onStage?.call((stage: 1, stages: 1, done: done, total: photos.length, bytes: false));
  }

  void save() {
    final batch = news;
    news = [];
    if (batch.isNotEmpty) saving = saving.then((_) => Isolate.run(_remembering(batch, memoDir)));
  }

  Future<void> worker() async {
    while (next < todo.length && !cancelled()) {
      final i = todo[next++], p = photos[i];
      try {
        final hash = await _hashOf(p.item.path);
        news.add(photos[i] = (item: p.item, modified: p.modified, hash: hash));
      } on Exception {
        // Formato que o aparelho não abre: não tenta de novo a cada análise. (Se o arquivo sumiu, não há o que guardar.)
        if (File(p.item.path).existsSync()) news.add(p);
      }
      done++;
      progress();
      if (news.length >= 500) save();
    }
  }

  progress();
  await Future.wait([for (var k = 0; k < _atOnce; k++) worker()]);
  save(); // também ao cancelar: a próxima continua daqui
  await saving;
  if (cancelled()) throw const JobCancelled();
  return Isolate.run(
    _grouping([
      for (final p in photos)
        if (p.hash != null) (p.item, p.hash!),
    ]),
  );
}

// Nível superior: a closure que vai ao isolate só leva estes valores.
List<_Photo> Function() _preparing(List<AnalysisItem> images, String? memoDir) =>
    () => _prepare(images, memoDir);
void Function() _remembering(List<_Photo> photos, String? memoDir) =>
    () => _remember(photos, memoDir);
List<AnalysisItem> Function() _grouping(List<(AnalysisItem, int)> photos) =>
    () => _grouped(photos);
