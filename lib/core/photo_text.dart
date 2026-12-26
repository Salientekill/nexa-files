import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'photo_ai.dart' show renderImage;

// Leitura do texto de uma foto no próprio aparelho: um modelo acha as linhas, outro lê cada uma (PP-OCRv5).

/// Os dois modelos. Uma interface para os testes não precisarem do motor nativo.
abstract class TextEngine {
  /// Mapa [h] × [w] com a chance de cada ponto ser texto.
  Future<List<num>> detect(Float32List input, int h, int w);

  /// Chance de cada letra em cada passo da faixa de [w] × [stripHeight].
  Future<List<num>> read(Float32List input, int w);

  Future<void> close();
}

/// Uma linha lida. [corners] em pixels da foto, na ordem da leitura: começo em cima, fim em cima, fim embaixo,
/// começo embaixo.
class TextLine {
  const TextLine(this.corners, this.text, this.score);
  final List<ui.Offset> corners;
  final String text;
  final double score; // 0 a 1

  double get height => (corners[3] - corners[0]).distance;
  double get width => (corners[1] - corners[0]).distance;
  ui.Offset get center => (corners[0] + corners[2]) / 2;
  double get angle => (corners[1] - corners[0]).direction;
}

const stripHeight = 48; // entrada do modelo que lê
const _detectSide = 1280; // maior lado na busca das linhas: menos que isto perde letra miúda de documento
const _maxStrip = 3200;
const _minScore = .5; // abaixo disto é textura ou rabisco, não texto

/// Lê [photo]. [cancelled] é consultado entre uma linha e outra. Sem texto, a lista vem vazia.
Future<List<TextLine>> readPhotoText(
  ui.Image photo,
  TextEngine engine, {
  void Function(double)? onProgress,
  bool Function()? cancelled,
}) async {
  final k = min(1.0, _detectSide / max(photo.width, photo.height));
  int side(int v) => max(32, (v * k / 32).round() * 32); // o modelo só aceita múltiplos de 32
  final w = side(photo.width), h = side(photo.height);
  final small = await renderImage(
    w,
    h,
    (c, all) => c
      ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
      ..drawImageRect(photo, _all(photo), all, _smooth),
  );
  final rgba = await _pixels(small);
  small.dispose();
  final map = await engine.detect(await _inputAway(rgba), h, w);
  if (cancelled?.call() ?? false) return const [];
  final sx = photo.width / w, sy = photo.height / h;
  final boxes = await _boxesAway(map, w, h);
  if (boxes.isEmpty) return const [];
  final all = [
    for (final b in boxes) [for (final p in b) ui.Offset(p.dx * sx, p.dy * sy)],
  ];
  onProgress?.call(.2);

  List<ui.Offset> turned(int i, int turn) => [for (var k = 0; k < 4; k++) all[i][(k + turn) % 4]];
  final ready = <(int, int), TextLine>{}; // as lidas para achar o sentido da foto não são lidas de novo
  Future<TextLine> read(int i, int turn, [Future<_Strip>? strip]) async {
    if (ready[(i, turn)] case final done?) return done;
    final corners = turned(i, turn);
    final (input, w) = await (strip ?? _strip(photo, corners));
    final (text, score) = decodeText(await engine.read(input, w));
    return ready[(i, turn)] = TextLine(corners, text, score);
  }

  final turn = await _reading(all, read);
  final out = <TextLine>[];
  Future<_Strip>? next;
  for (var i = 0; i < all.length; i++) {
    if (cancelled?.call() ?? false) return const [];
    final strip = next;
    // A faixa seguinte é preparada enquanto o modelo lê esta.
    next = i + 1 < all.length && !ready.containsKey((i + 1, turn)) ? _strip(photo, turned(i + 1, turn)) : null;
    next?.ignore();
    final line = await read(i, turn, strip);
    if (_worth(line)) out.add(line);
    onProgress?.call(.2 + .8 * (i + 1) / all.length);
  }
  return sortLines(out);
}

final _useful = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Ícones e texturas costumam virar uma letra solta ou só pontuação.
bool _worth(TextLine l) =>
    l.score >= _minScore &&
    _useful.hasMatch(l.text) &&
    (l.text.length > 1 || l.score > .9 && RegExp(r'\d').hasMatch(l.text));

/// Quantos quartos de volta a foto precisa: a maioria das fotos vem em pé, e só as três linhas mais compridas
/// são lidas nos outros sentidos quando algo não parece certo.
Future<int> _reading(List<List<ui.Offset>> boxes, Future<TextLine> Function(int, int) read) async {
  double long(List<ui.Offset> b) => max((b[1] - b[0]).distance, (b[3] - b[0]).distance);
  final order = [for (var i = 0; i < boxes.length; i++) i]..sort((a, b) => long(boxes[b]).compareTo(long(boxes[a])));
  final sample = order.take(3).toList();
  final tall =
      sample.map((i) => boxes[i]).where((b) => (b[3] - b[0]).distance > (b[1] - b[0]).distance * 1.5).length * 2 >
      sample.length;
  Future<double> score(int turn) async {
    var sum = 0.0;
    for (final i in sample) {
      sum += (await read(i, turn)).score;
    }
    return sum / sample.length;
  }

  final first = tall ? 1 : 0, other = first + 2;
  final now = await score(first);
  if (now >= .9) return first;
  return await score(other) > now ? other : first;
}

typedef _Strip = (Float32List input, int width);

/// A linha entre os cantos [c], endireitada e na altura que o modelo lê.
Future<_Strip> _strip(ui.Image photo, List<ui.Offset> c) async {
  final h = (c[3] - c[0]).distance, w = (c[1] - c[0]).distance;
  final scale = stripHeight / max(h, 1);
  final sw = (w * scale).round().clamp(stripHeight, _maxStrip);
  final strip = await renderImage(
    sw,
    stripHeight,
    (canvas, all) => canvas
      ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
      ..scale(sw / max(w, 1), scale)
      ..rotate(-(c[1] - c[0]).direction)
      ..translate(-c[0].dx, -c[0].dy)
      ..drawImage(photo, ui.Offset.zero, _smooth),
  );
  final rgba = await _pixels(strip);
  strip.dispose();
  return (readInput(rgba), sw);
}

final _smooth = ui.Paint()..filterQuality = ui.FilterQuality.medium;
ui.Rect _all(ui.Image i) => ui.Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());
Future<Uint8List> _pixels(ui.Image i) async => (await i.toByteData())!.buffer.asUint8List();

// Nível superior: a closure vai para outro isolate e não pode levar a foto junto.
Future<Float32List> _inputAway(Uint8List rgba) => Isolate.run(() => detectInput(rgba));
Future<List<List<ui.Offset>>> _boxesAway(List<num> map, int w, int h) => Isolate.run(() => findBoxes(map, w, h));

/// Canais separados, em azul-verde-vermelho e com a normalização do treino.
Float32List detectInput(Uint8List rgba) => _planes(rgba, const [.485, .456, .406], const [.229, .224, .225]);
Float32List readInput(Uint8List rgba) => _planes(rgba, const [.5, .5, .5], const [.5, .5, .5]);

Float32List _planes(Uint8List rgba, List<double> mean, List<double> std) {
  final n = rgba.length ~/ 4, out = Float32List(n * 3);
  for (var c = 0; c < 3; c++) {
    final from = 2 - c, m = mean[c], s = std[c], at = c * n;
    for (var i = 0; i < n; i++) {
      out[at + i] = (rgba[i * 4 + from] / 255 - m) / s;
    }
  }
  return out;
}

/// Retângulos (inclinados ou não) em volta de cada mancha de texto do mapa. O 1º canto é o de cima à esquerda.
List<List<ui.Offset>> findBoxes(List<num> map, int w, int h, {double level = .3, double minScore = .6}) {
  final seen = Uint8List(w * h), out = <List<ui.Offset>>[];
  final stack = <int>[];
  for (var start = 0; start < w * h; start++) {
    if (seen[start] != 0 || map[start] <= level) continue;
    seen[start] = 1;
    stack.add(start);
    final left = <int, int>{}, right = <int, int>{}; // pontas de cada fileira: bastam para o contorno
    var sum = 0.0, n = 0;
    while (stack.isNotEmpty) {
      final p = stack.removeLast(), x = p % w, y = p ~/ w;
      sum += map[p];
      n++;
      left[y] = min(left[y] ?? x, x);
      right[y] = max(right[y] ?? x, x);
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx, ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
          final q = ny * w + nx;
          if (seen[q] != 0 || map[q] <= level) continue;
          seen[q] = 1;
          stack.add(q);
        }
      }
    }
    if (n < 10 || sum / n < minScore) continue;
    final box = smallestBox([
      for (final MapEntry(key: y, value: x) in left.entries) ...[
        ui.Offset(x.toDouble(), y.toDouble()),
        ui.Offset(x.toDouble(), y + 1.0),
        ui.Offset(right[y]! + 1.0, y.toDouble()),
        ui.Offset(right[y]! + 1.0, y + 1.0),
      ],
    ]);
    final u = box[1] - box[0], v = box[3] - box[0], bw = u.distance, bh = v.distance;
    if (min(bw, bh) < 3) continue;
    // O modelo marca só o miolo da linha: volta ao tamanho das letras.
    final grow = bw * bh * 1.5 / (2 * (bw + bh)), du = u / bw * grow, dv = v / bh * grow;
    out.add([box[0] - du - dv, box[1] + du - dv, box[2] + du + dv, box[3] - du + dv]);
  }
  return out;
}

/// Menor retângulo em volta de [points], com o lado de cima entre -45° e 45°.
List<ui.Offset> smallestBox(List<ui.Offset> points) {
  final hull = _hull(points);
  var best = double.infinity;
  late List<ui.Offset> box;
  for (var i = 0; i < hull.length; i++) {
    final edge = hull[(i + 1) % hull.length] - hull[i];
    if (edge.distance == 0) continue;
    var a = edge.direction;
    while (a > pi / 4) {
      a -= pi / 2;
    }
    while (a <= -pi / 4) {
      a += pi / 2;
    }
    final u = ui.Offset(cos(a), sin(a)), v = ui.Offset(-u.dy, u.dx);
    var l = double.infinity, r = -l, t = l, b = -l;
    for (final p in hull) {
      final x = p.dx * u.dx + p.dy * u.dy, y = p.dx * v.dx + p.dy * v.dy;
      l = min(l, x);
      r = max(r, x);
      t = min(t, y);
      b = max(b, y);
    }
    if ((r - l) * (b - t) >= best) continue;
    best = (r - l) * (b - t);
    box = [u * l + v * t, u * r + v * t, u * r + v * b, u * l + v * b];
  }
  return box;
}

List<ui.Offset> _hull(List<ui.Offset> points) {
  final p = [...points]..sort((a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy));
  List<ui.Offset> half(Iterable<ui.Offset> points) {
    final out = <ui.Offset>[];
    for (final q in points) {
      while (out.length > 1) {
        final a = out[out.length - 1] - out[out.length - 2], b = q - out[out.length - 2];
        if (a.dx * b.dy - a.dy * b.dx > 0) break;
        out.removeLast();
      }
      out.add(q);
    }
    return out..removeLast();
  }

  return [...half(p), ...half(p.reversed)];
}

/// A saída do modelo em texto: a letra mais provável de cada passo, sem as repetidas seguidas nem os vazios.
(String, double) decodeText(List<num> scores) {
  final classes = _letters.length + 2; // 0 = vazio; a última = espaço
  final out = StringBuffer();
  var last = 0, sum = 0.0, n = 0;
  for (var at = 0; at + classes <= scores.length; at += classes) {
    var best = 0;
    for (var c = 1; c < classes; c++) {
      if (scores[at + c] > scores[at + best]) best = c;
    }
    if (best != 0 && best != last) {
      out.write(best == classes - 1 ? ' ' : _letters[best - 1]);
      sum += scores[at + best];
      n++;
    }
    last = best;
  }
  // Em foto ruim o cifrão parece um S; com centavos depois, só pode ser dinheiro.
  final text = out.toString().trim().replaceAll(RegExp(r'\bRS(?=\s?[\d.]+[,.]\d{2}\b)'), r'R$');
  return (text, n == 0 ? 0 : sum / n);
}

/// Fileiras de cima para baixo e, em cada uma, da esquerda para a direita, na inclinação do próprio texto.
List<List<TextLine>> textRows(List<TextLine> lines) {
  if (lines.isEmpty) return const [];
  final tilt = ([...lines]..sort((a, b) => b.width.compareTo(a.width))).first.angle;
  final u = ui.Offset(cos(tilt), sin(tilt));
  double x(TextLine l) => l.center.dx * u.dx + l.center.dy * u.dy - l.width / 2;
  double y(TextLine l) => l.center.dy * u.dx - l.center.dx * u.dy;
  final rows = <List<TextLine>>[];
  for (final l in [...lines]..sort((a, b) => y(a).compareTo(y(b)))) {
    final row = rows.lastOrNull;
    final same = row != null && (y(l) - y(row.last)).abs() < min(l.height, row.last.height) * .5;
    same ? row.add(l) : rows.add([l]);
  }
  for (final r in rows) {
    r.sort((a, b) => x(a).compareTo(x(b)));
  }
  return rows;
}

List<TextLine> sortLines(List<TextLine> lines) => [for (final r in textRows(lines)) ...r];

/// O texto para copiar: cada fileira numa linha, e uma linha em branco onde a foto tem um espaço maior.
String joinLines(List<TextLine> lines) {
  final out = StringBuffer();
  List<TextLine>? before;
  for (final row in textRows(lines)) {
    if (before != null) {
      final gap = (row.first.center - before.first.center);
      final a = row.first.angle, down = (gap.dy * cos(a) - gap.dx * sin(a)).abs();
      out.write(down > max(row.first.height, before.first.height) * 1.35 ? '\n\n' : '\n');
    }
    for (final (i, l) in row.indexed) {
      if (i > 0) {
        final space = (l.center - row[i - 1].center).distance - (l.width + row[i - 1].width) / 2;
        out.write(space > l.height ? '  ' : ' '); // coluna separada ou a mesma frase partida em duas
      }
      out.write(l.text);
    }
    before = row;
  }
  return out.toString();
}

/// As letras que o modelo conhece, na ordem dele.
final _letters = [for (final r in _dictionary.runes) String.fromCharCode(r)];
const _dictionary =
    '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyzÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖ×ØÙÚÛ'
    'ÜÝÞßàáâãäåæçèéêëìíîïðñòóôõö÷øùúûüýþÿĀāĂăĄąĆćĈĉĊċČčĎďĐđĒēĔĕĖėĘęĚěĜĝĞğĠġĢģĤĥĦħĨĩĪīĬĭĮįİıĲĳĴĵ'
    'ĶķĸĹĺĻļĽľĿŀŁłŃńŅņŇňŉŊŋŌōŎŏŐőŒœŔŕŖŗŘřŚśŜŝŞşŠšŢţŤťŦŧŨũŪūŬŭŮůŰűŲųŴŵŶŷŸŹźŻżŽžſƀƁƂƃƄƅƆƇƈƉƊƋƌƍƎƏ'
    'ƐƑƒƓƔƕƖƗƘƙƚƛƜƝƞƟƠơƢƣƤƥƦƧƨƩƪƫƬƭƮƯưƱƲƳƴƵƶƷƸƹƺƻƼƽƾƿǀǁǂǃǄǅǆǇǈǉǊǋǌǍǎǏǐǑǒǓǔǕǖǗǘǙǚǛǜǝǞǟǠǡǢǣǤǥǦǧǨǩ'
    'ǪǫǬǭǮǯǰǱǲǳǴǵǶǷǸǹǺǻǼǽǾǿȀȁȂȃȄȅȆȇȈȉȊȋȌȍȎȏȐȑȒȓȔȕȖȗȘșȚțȜȝȞȟȠȡȢȣȤȥȦȧȨȩȪȫȬȭȮȯȰȱȲȳȴȵȶȷȸȹȺȻȼȽȾȿɀɁɂɃ'
    'ɄɅɆɇɈɉɊɋɌɍɎɏ!"#\$%&\'()*+,-./:;<=>?@[\\]_`{|}^~©®℉№Ω℮™∆✓✔✗✘✕☑☒●▪▫◼▶◀⬆¤¦§¨ª«¬¯°²³´µ¶¸¹º»¼½¾¿×‐'
    '‑‒—―‖‗‘’‚‛“”„‟†‡‣․…‧‰‴‵‶‷‸‹›※‼‽‾−₤₡₹₽₴₿¢€£¥ⅠⅡⅢⅣⅤⅥⅦⅧⅨⅩⅪⅫⅰⅱⅲⅳⅴⅵⅶⅷⅸⅹⅺⅻ➀➁➂➃➄➅➆➇➈➉➊➋➌➍➎➏➐➑➒➓❶❷❸'
    '❹❺❻❼❽❾❿①②③④⑤⑥⑦⑧⑨⑩↑→↓↕←↔⇒⇐⇔∀∃∄∴∵∝∞∩∪∂∫∬∭∮∯∰∑∏√∛∜∱∲∳∶∷∼∖∗≈≠≡≤≥⊂⊃⊥⊾⊿□∥∋ƒ′″ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒ'
    'ÓÔÕÖØÙÚÛÜÝÞàáâãäåæçèéêëìíîïðñòóôõöøùúûüýþÿΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩαβγδεζηθικλμνξοπρσςτυφχψ'
    'ωÅℏ⌀⍺⍵𝑢𝜓०‥︽﹥•÷∕∙⋅·±∓∟∠∡∢℧☺';
