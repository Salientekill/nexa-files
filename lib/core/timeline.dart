import 'dart:typed_data';
import 'dart:ui' show Color, Size;

import 'package:pro_video_editor/pro_video_editor.dart' show ClipTransitionType;

const minClip = Duration(milliseconds: 200);
const photoLength = Duration(seconds: 3);
const maxPhotoLength = Duration(minutes: 1);

Duration _clamp(Duration v, Duration lo, Duration hi) => v < lo ? lo : (v > hi ? hi : v);
Duration _min(Duration a, Duration b) => a < b ? a : b;

/// Passagem de um trecho para o seguinte.
typedef Passage = ({ClipTransitionType type, Duration length});

/// Troca a cor [key] do vídeo por outro fundo: a cor [fill], ou a foto/vídeo [backdrop].
class GreenScreen {
  const GreenScreen({
    required this.key,
    required this.similarity,
    this.fill = const Color(0xFF000000),
    this.backdrop,
    this.length = Duration.zero,
    this.still,
  });

  final Color key;
  final double similarity; // quão longe da cor ainda some
  final Color fill;
  final String? backdrop;
  final Duration length; // do vídeo de fundo; zero = foto
  final Uint8List? still; // primeiro quadro do vídeo de fundo, para a prévia

  GreenScreen copyWith({Color? key, double? similarity}) => GreenScreen(
    key: key ?? this.key,
    similarity: similarity ?? this.similarity,
    fill: fill,
    backdrop: backdrop,
    length: length,
    still: still,
  );

  GreenScreen withFill(Color fill) => GreenScreen(key: key, similarity: similarity, fill: fill);

  GreenScreen withBackdrop(String path, {Duration length = Duration.zero, Uint8List? still}) =>
      GreenScreen(key: key, similarity: similarity, backdrop: path, length: length, still: still);

  /// Quanto usar do vídeo de fundo em cada volta, até cobrir [need].
  List<Duration> loops(Duration need) => [
    for (var left = need; left > Duration.zero && length > Duration.zero; left -= length) _min(left, length),
  ];
}

/// Um trecho de vídeo, ou uma foto parada ([start] é sempre zero e [end] é quanto ela dura).
class TimelineClip {
  const TimelineClip({
    required this.id,
    required this.path,
    required this.size,
    required this.source,
    required this.end,
    this.isPhoto = false,
    this.start = Duration.zero,
    this.speed = 1,
    this.volume = 1,
    this.passage,
    this.green,
  });

  final int id;
  final String path;
  final Size size;
  final Duration source; // duração do arquivo
  final Duration start, end; // parte usada do arquivo
  final bool isPhoto;
  final double speed, volume;
  final Passage? passage; // para o próximo trecho
  final GreenScreen? green;

  Duration get length => (end - start) * (1 / speed);

  TimelineClip copyWith({
    int? id,
    Duration? start,
    Duration? end,
    double? speed,
    double? volume,
    Passage? Function()? passage,
    GreenScreen? Function()? green,
  }) => TimelineClip(
    id: id ?? this.id,
    path: path,
    size: size,
    source: source,
    isPhoto: isPhoto,
    start: start ?? this.start,
    end: end ?? this.end,
    speed: speed ?? this.speed,
    volume: volume ?? this.volume,
    passage: passage == null ? this.passage : passage(),
    green: green == null ? this.green : green(),
  );
}

/// Algo que aparece ou toca entre [start] e [end] da linha do tempo.
sealed class TimelineSpan {
  const TimelineSpan({required this.id, required this.start, required this.end});
  final int id;
  final Duration start, end;

  TimelineSpan at(Duration start, Duration end);
}

/// Texto, desenho ou figura: uma imagem transparente do tamanho do quadro.
class OverlaySpan extends TimelineSpan {
  const OverlaySpan({required super.id, required super.start, required super.end, required this.image});
  final Uint8List image;

  @override
  OverlaySpan at(Duration start, Duration end) => OverlaySpan(id: id, start: start, end: end, image: image);
}

/// Música; recomeça se for mais curta que o espaço.
class MusicSpan extends TimelineSpan {
  const MusicSpan({
    required super.id,
    required super.start,
    required super.end,
    required this.path,
    required this.source,
    this.volume = 1,
    this.duck = true,
  });
  final String path;
  final Duration source;
  final double volume;
  final bool duck; // abaixa quando há som nos vídeos

  @override
  MusicSpan at(Duration start, Duration end) => copyWith(start: start, end: end);

  MusicSpan copyWith({Duration? start, Duration? end, double? volume, bool? duck}) => MusicSpan(
    id: id,
    start: start ?? this.start,
    end: end ?? this.end,
    path: path,
    source: source,
    volume: volume ?? this.volume,
    duck: duck ?? this.duck,
  );
}

/// Projeto do editor de vídeo. Imutável: cada edição devolve outro, e o "desfazer" é só guardar os anteriores.
class Timeline {
  const Timeline({this.clips = const [], this.spans = const [], this.aspect});

  final List<TimelineClip> clips;
  final List<TimelineSpan> spans;
  final double? aspect; // largura / altura; null = a do primeiro trecho

  Timeline copyWith({List<TimelineClip>? clips, List<TimelineSpan>? spans, double? Function()? aspect}) =>
      Timeline(clips: clips ?? this.clips, spans: spans ?? this.spans, aspect: aspect == null ? this.aspect : aspect());

  Duration get total => startOf(clips.length);

  Duration startOf(int index) => clips.take(index).fold(Duration.zero, (t, c) => t + c.length);

  /// Trecho que está na tela em [t] e o ponto do arquivo dele; depois do fim, o último quadro.
  (int, Duration) at(Duration t) {
    var from = Duration.zero;
    for (final (i, c) in clips.indexed) {
      if (t < from + c.length || i == clips.length - 1) {
        return (i, _clamp(c.start + (t - from) * c.speed, c.start, c.end));
      }
      from += c.length;
    }
    return (-1, Duration.zero);
  }

  /// Corta em dois o trecho que está em [t]; null se for perto demais de uma ponta.
  Timeline? split(Duration t, int newId) {
    final (i, at) = this.at(t);
    if (i < 0) return null;
    final c = clips[i];
    final left = c.copyWith(end: at, passage: () => null);
    final right = c.isPhoto
        ? c.copyWith(id: newId, end: c.end - at)
        : c.copyWith(id: newId, start: at); // a passagem para o próximo fica na segunda parte
    if (left.length < minClip || right.length < minClip) return null;
    return copyWith(clips: [...clips.take(i), left, right, ...clips.skip(i + 1)]);
  }

  /// Muda uma ponta do trecho em [by] (tempo da linha do tempo, já com a velocidade).
  Timeline trim(int index, {required bool left, required Duration by}) {
    final c = clips[index];
    final step = by * c.speed, least = minClip * c.speed;
    if (c.isPhoto) {
      return replace(index, c.copyWith(end: _clamp(left ? c.end - step : c.end + step, least, maxPhotoLength)));
    }
    return replace(
      index,
      left
          ? c.copyWith(start: _clamp(c.start + step, Duration.zero, c.end - least))
          : c.copyWith(end: _clamp(c.end + step, c.start + least, c.source)),
    );
  }

  Timeline replace(int index, TimelineClip clip) =>
      copyWith(clips: [...clips.take(index), clip, ...clips.skip(index + 1)]);

  Timeline removeClip(int index) => copyWith(clips: [...clips.take(index), ...clips.skip(index + 1)]);

  Timeline duplicate(int index, int newId) => copyWith(
    clips: [
      ...clips.take(index + 1),
      clips[index].copyWith(id: newId),
      ...clips.skip(index + 1),
    ],
  );

  /// Leva o trecho para a posição [to], contada na lista já pronta.
  Timeline move(int from, int to) {
    final rest = removeClip(from).clips;
    return copyWith(clips: [...rest.take(to), clips[from], ...rest.skip(to)]);
  }

  Timeline putSpan(TimelineSpan span) => spans.any((s) => s.id == span.id)
      ? copyWith(spans: [for (final s in spans) s.id == span.id ? span : s])
      : copyWith(spans: [...spans, span]);

  Timeline removeSpan(int id) => copyWith(spans: [...spans.where((s) => s.id != id)]);

  /// Passagem depois do trecho [index], com a duração que cabe: no máximo metade de cada vizinho.
  Passage? passageAfter(int index) {
    final p = clips[index].passage;
    if (p == null || index >= clips.length - 1) return null;
    return (type: p.type, length: _min(p.length, _min(clips[index].length, clips[index + 1].length) ~/ 2));
  }

  /// Quanto os vizinhos se sobrepõem: encurta o vídeo final. Escurecer e clarear não sobrepõem.
  Duration _overlap(int index) => switch (passageAfter(index)) {
    null || (type: ClipTransitionType.fadeToBlack || ClipTransitionType.fadeToWhite, length: _) => Duration.zero,
    final p => p.length,
  };

  /// Tempo no vídeo exportado do ponto [t] da linha do tempo.
  Duration toOutput(Duration t) {
    var out = t;
    var end = Duration.zero;
    for (var i = 0; i < clips.length - 1; i++) {
      end += clips[i].length;
      if (t < end) break;
      out -= _overlap(i);
    }
    return out;
  }

  /// Tamanho do quadro exportado, sempre par (exigência dos codificadores).
  Size get canvas {
    if (clips.isEmpty) return const Size(1280, 720);
    final first = clips.first;
    var width = first.size.width, height = first.size.height;
    final longest = width > height ? width : height;
    final limit = first.isPhoto || aspect != null ? 1920.0 : longest;
    final side = longest < limit ? longest : limit;
    final ratio = aspect ?? width / height;
    (width, height) = ratio >= 1 ? (side, side / ratio) : (side * ratio, side);
    double even(double v) => (v / 2).round() * 2.0;
    return Size(even(width), even(height));
  }
}
