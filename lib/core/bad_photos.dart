import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'analysis.dart';
import 'file_kinds.dart';
import 'file_memo.dart';
import 'fs.dart';
import 'jobs.dart';
import 'photo_ai.dart' show decodePhoto;
import 'storage_index.dart';

// Fotos tremidas, escuras ou com o dedo na lente. Só sugere: quem apaga é a pessoa. Por isso a régua é exigente, e na
// dúvida a foto fica de fora.

enum BadPhoto { shaky, dark, finger }

const _side = 800; // menor que isto esconde o tremido; maior só demora
const _tiles = 6;
const _memo = 'ruins';

/// De 0 (nítida) a 1. Nas fotos medidas, as boas ficaram até 0,28 e um desfoque leve passou de 0,40.
const shakyFrom = .38;

/// O tom de cinza de [rgba].
Uint8List _grey(Uint8List rgba) {
  final out = Uint8List(rgba.length ~/ 4);
  for (var i = 0, p = 0; i < out.length; i++, p += 4) {
    out[i] = (299 * rgba[p] + 587 * rgba[p + 1] + 114 * rgba[p + 2]) ~/ 1000;
  }
  return out;
}

/// Quanto a foto está sem nitidez. Borra de novo cada pedaço e vê quanto muda: o nítido muda muito, o tremido quase
/// nada (Crété-Roffet, 2007). Vale a direção pior, porque o tremido tem direção, e valem os pedaços mais nítidos: um
/// retrato com o fundo desfocado é uma foto boa. null: lisa demais para dizer.
double? blurOf(Uint8List grey, int w, int h) {
  final sum = Float64List(_tiles * _tiles * 4); // por pedaço: variação e perda, em x e em y
  final count = Int32List(_tiles * _tiles);
  void run({required bool across}) {
    final lines = across ? h : w, length = across ? w : h, step = across ? 1 : w, o = across ? 0 : 2;
    final prefix = Int32List(length + 1);
    for (var l = 0; l < lines; l++) {
      final start = across ? l * w : l;
      for (var i = 0; i < length; i++) {
        prefix[i + 1] = prefix[i] + grey[start + i * step];
      }
      double mean(int i) {
        final a = max(0, i - 4), b = min(length, i + 5);
        return (prefix[b] - prefix[a]) / (b - a);
      }

      var before = mean(0);
      for (var i = 1; i < length; i++) {
        final now = mean(i);
        final d = (grey[start + i * step] - grey[start + (i - 1) * step]).abs();
        final lost = d - (now - before).abs();
        before = now;
        final x = across ? i : l, y = across ? l : i;
        final t = (y * _tiles ~/ h) * _tiles + x * _tiles ~/ w;
        sum[t * 4 + o] += d;
        if (lost > 0) sum[t * 4 + o + 1] += lost;
        if (across) count[t]++;
      }
    }
  }

  run(across: true);
  run(across: false);
  final found = <double>[];
  for (var t = 0; t < count.length; t++) {
    final x = sum[t * 4], y = sum[t * 4 + 2], n = count[t];
    if (n == 0 || x / n < 1.2 || y / n < 1.2) continue; // céu, parede: não diz nada
    found.add(max(1 - sum[t * 4 + 1] / x, 1 - sum[t * 4 + 3] / y));
  }
  if (found.length < 3) return null;
  found.sort();
  return found[found.length ~/ 6];
}

bool _isDark(Uint8List grey) {
  final histogram = Int32List(256);
  var total = 0;
  for (final g in grey) {
    histogram[g]++;
    total += g;
  }
  if (total / grey.length > 26) return false;
  // Nem os pontos mais claros aparecem: uma cidade à noite, com luzes, não é uma foto escura.
  var above = 0, at = 255;
  while (at > 0 && (above += histogram[at]) < grey.length * .03) {
    at--;
  }
  return at < 70;
}

const _grid = 16;

/// Uma mancha lisa, avermelhada ou bem escura, que entra por uma borda e cobre parte da foto enquanto o resto tem
/// detalhe.
bool _hasFinger(Uint8List rgba, Uint8List grey, int w, int h) {
  const n = _grid * _grid;
  final r = Float64List(n), g = Float64List(n), b = Float64List(n), rough = Float64List(n), count = Int32List(n);
  for (var y = 1; y < h; y += 2) {
    for (var x = 1; x < w; x++) {
      final t = (y * _grid ~/ h) * _grid + x * _grid ~/ w, i = y * w + x;
      r[t] += rgba[i * 4];
      g[t] += rgba[i * 4 + 1];
      b[t] += rgba[i * 4 + 2];
      rough[t] += (grey[i] - grey[i - 1]).abs() + (grey[i] - grey[i - w]).abs();
      count[t]++;
    }
  }
  final finger = List.filled(n, false);
  var detailed = 0;
  for (var t = 0; t < n; t++) {
    final c = max(1, count[t]), red = r[t] / c, green = g[t] / c, blue = b[t] / c, flat = rough[t] / c < 3;
    if (rough[t] / c > 7) detailed++;
    final skin = red > 45 && red > green * 1.45 && red > blue * 1.35 && blue > green * .55;
    finger[t] = flat && skin;
  }
  if (detailed < n * .25) return false;
  // Só o que está ligado a uma borda.
  final seen = List.filled(n, false), queue = <int>[];
  for (var t = 0; t < n; t++) {
    final x = t % _grid, y = t ~/ _grid;
    if (finger[t] && (x == 0 || y == 0 || x == _grid - 1 || y == _grid - 1)) {
      seen[t] = true;
      queue.add(t);
    }
  }
  for (var i = 0; i < queue.length; i++) {
    final x = queue[i] % _grid, y = queue[i] ~/ _grid;
    for (final (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]) {
      if (nx < 0 || ny < 0 || nx >= _grid || ny >= _grid) continue;
      final t = ny * _grid + nx;
      if (finger[t] && !seen[t]) {
        seen[t] = true;
        queue.add(t);
      }
    }
  }
  // Uma faixa de ponta a ponta em cima ou embaixo é céu ou chão.
  bool whole(int row) => [for (var x = 0; x < _grid; x++) seen[row * _grid + x]].every((v) => v);
  return queue.length >= n * .1 && queue.length <= n * .6 && !whole(0) && !whole(_grid - 1);
}

/// O problema da foto de [w]×[h] pontos, ou null se parece boa.
BadPhoto? judgePhoto(Uint8List rgba, int w, int h) {
  if (w < 64 || h < 64) return null;
  final grey = _grey(rgba);
  if (_isDark(grey)) return BadPhoto.dark;
  if (_hasFinger(rgba, grey, w, h)) return BadPhoto.finger;
  final blur = blurOf(grey, w, h);
  return blur != null && blur > shakyFrom ? BadPhoto.shaky : null;
}

/// Só o que saiu de uma câmera: em prints e imagens recebidas, borrado costuma ser de propósito.
bool isCameraPhoto(String path) {
  if (!const {'jpg', 'jpeg', 'heic', 'heif'}.contains(extensionOf(path))) return false;
  final low = path.replaceAll('\\', '/').toLowerCase();
  if (low.contains('screenshot')) return false;
  return !Platform.isAndroid || low.contains('/dcim/');
}

typedef BadFound = ({AnalysisItem item, BadPhoto problem});

/// Para o isolate do índice.
List<AnalysisItem> Function(StorageIndex) cameraPhotosQuery(String root, List<String> hidden) =>
    (idx) => [
      for (final p in idx.filesOfKind(root, FileKind.image, skipNomedia: true))
        if (isCameraPhoto(p.path) && !hidden.any((h) => isWithin(h, p.path))) p,
    ];

Map<String, Object?> Function() _known(List<AnalysisItem> photos, String? dir) => () {
  final memo = FileMemo.open(dir, _memo);
  return {
    for (final p in photos)
      if (memo.entry(p.path) case (final size, final ms, final value)
          when size == p.size && ms == p.modified?.millisecondsSinceEpoch)
        p.path: value,
  };
};
void Function() _remember(List<(String, MemoEntry)> news, String? dir) =>
    () => FileMemo.append(dir, _memo, news);
int Function() _judge(TransferableTypedData data, int w, int h) =>
    () => judgePhoto(data.materialize().asUint8List(), w, h)?.index ?? -1;

/// Olha cada foto de [photos] e devolve as que parecem ruins, mais novas primeiro. O que já foi visto fica guardado em
/// [memoDir].
Job<List<BadFound>> badPhotosJob(
  Future<List<AnalysisItem>> photos, {
  void Function(int done, int total)? onProgress,
  String? memoDir,
}) {
  var cancelled = false;
  Future<List<BadFound>> run() async {
    final all = await photos;
    final known = await Isolate.run(_known(all, memoDir));
    final todo = [
      for (final p in all)
        if (!known.containsKey(p.path)) p,
    ];
    var next = 0, done = all.length - todo.length, news = <(String, MemoEntry)>[];
    var saving = Future<void>.value();
    void save() {
      final batch = news;
      news = [];
      if (batch.isNotEmpty) saving = saving.then((_) => Isolate.run(_remember(batch, memoDir)));
    }

    Future<void> worker() async {
      while (next < todo.length && !cancelled) {
        final p = todo[next++];
        var value = -1;
        try {
          final image = await decodePhoto(p.path, _side);
          final w = image.width, h = image.height;
          final rgba = (await image.toByteData())!.buffer.asUint8List();
          image.dispose();
          value = await Isolate.run(_judge(TransferableTypedData.fromList([rgba]), w, h));
        } on Object {
          // Formato que o aparelho não abre, ou sumiu: não é "ruim".
        }
        known[p.path] = value;
        news.add((p.path, (p.size, p.modified?.millisecondsSinceEpoch ?? 0, value)));
        done++;
        onProgress?.call(done, all.length);
        if (news.length >= 200) save();
      }
    }

    onProgress?.call(done, all.length);
    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
    save(); // também ao parar: a próxima continua daqui
    await saving;
    if (cancelled) throw const JobCancelled();
    return [
      for (final p in all)
        if (known[p.path] case final int v when v >= 0 && v < BadPhoto.values.length)
          (item: p, problem: BadPhoto.values[v]),
    ];
  }

  return Job.wrap(run(), onCancel: () => cancelled = true);
}
