import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/timeline.dart';
import 'package:pro_video_editor/pro_video_editor.dart' show ClipTransitionType;

Duration s(num v) => Duration(milliseconds: (v * 1000).round());

TimelineClip video(int id, num length, {double speed = 1, Passage? passage}) => TimelineClip(
  id: id,
  path: '$id.mp4',
  size: const Size(1280, 720),
  source: s(length),
  end: s(length),
  speed: speed,
  passage: passage,
);

void main() {
  final t = Timeline(clips: [video(1, 10), video(2, 4, speed: 2), video(3, 6)]);

  test('posições levam a velocidade em conta', () {
    expect(t.total, s(18));
    expect(t.startOf(2), s(12));
    expect(t.at(s(11)), (1, s(2)));
    expect(t.at(s(99)), (2, s(6)));
    expect(const Timeline().at(s(1)).$1, -1);
  });

  test('cortar em dois não perde nem repete nada; perto da ponta não corta', () {
    final cut = t.split(s(11), 9)!;
    expect(cut.total, t.total);
    expect(
      [for (final c in cut.clips) (c.id, c.start, c.end)],
      [(1, s(0), s(10)), (2, s(0), s(2)), (9, s(2), s(4)), (3, s(0), s(6))],
    );
    expect(t.split(s(10.1), 9), isNull);
    expect(t.clips.length, 3); // o original não muda
  });

  test('cortar uma foto divide o tempo dela', () {
    const photo = TimelineClip(
      id: 1,
      path: 'a.jpg',
      size: Size(4000, 3000),
      source: Duration.zero,
      end: photoLength,
      isPhoto: true,
    );
    final cut = const Timeline(clips: [photo]).split(s(1), 2)!;
    expect([for (final c in cut.clips) (c.start, c.end)], [(s(0), s(1)), (s(0), s(2))]);
    expect(const Timeline(clips: [photo]).trim(0, left: false, by: s(500)).total, maxPhotoLength);
  });

  test('aparar respeita o arquivo e o mínimo', () {
    expect(t.trim(0, left: true, by: s(3)).clips[0].start, s(3));
    expect(t.trim(0, left: true, by: s(-3)).clips[0].start, s(0));
    expect(t.trim(0, left: true, by: s(30)).clips[0].length, minClip);
    expect(t.trim(1, left: false, by: s(-1)).clips[1].end, s(2)); // 1 s na tela = 2 s do arquivo a 2×
    expect(t.trim(1, left: false, by: s(9)).clips[1].end, s(4));
  });

  test('mover, duplicar e remover', () {
    List<int> ids(Timeline t) => [for (final c in t.clips) c.id];
    expect(ids(t.move(0, 2)), [2, 3, 1]);
    expect(ids(t.move(2, 0)), [3, 1, 2]);
    expect(ids(t.move(1, 1)), [1, 2, 3]);
    expect(ids(t.duplicate(0, 7)), [1, 7, 2, 3]);
    expect(ids(t.removeClip(1)), [1, 3]);
  });

  test('transição que sobrepõe encurta o vídeo e adianta o que vem depois', () {
    final p = Timeline(
      clips: [
        video(1, 10, passage: (type: ClipTransitionType.dissolve, length: s(1))),
        video(2, 1, passage: (type: ClipTransitionType.fadeToBlack, length: s(1))),
        video(3, 6, passage: (type: ClipTransitionType.slide, length: s(1))),
      ],
    );
    expect(p.passageAfter(0)!.length, s(.5)); // metade do vizinho de 1 s
    expect(p.passageAfter(2), isNull); // o último não tem para onde passar
    expect(p.toOutput(s(5)), s(5));
    expect(p.toOutput(s(10)), s(9.5));
    expect(p.toOutput(p.total), s(16.5)); // escurecer não encurta
  });

  test('quadro: do primeiro vídeo, par, e fotos limitadas a 1920', () {
    expect(t.canvas, const Size(1280, 720));
    expect(t.copyWith(aspect: () => 9 / 16).canvas, const Size(720, 1280));
    const photo = TimelineClip(
      id: 1,
      path: 'a.jpg',
      size: Size(3000, 4001),
      source: Duration.zero,
      end: photoLength,
      isPhoto: true,
    );
    expect(const Timeline(clips: [photo]).canvas, const Size(1440, 1920));
  });

  test('faixas: trocar mantém a ordem, remover tira só a certa', () {
    final a = OverlaySpan(id: 1, start: s(0), end: s(2), image: Uint8List(0));
    final b = MusicSpan(id: 2, start: s(0), end: s(9), path: 'm.mp3', source: s(60));
    final x = t.putSpan(a).putSpan(b).putSpan(a.at(s(1), s(3)));
    expect([for (final e in x.spans) (e.id, e.start)], [(1, s(1)), (2, s(0))]);
    expect(x.removeSpan(1).spans.single, b);
  });

  test('fundo verde: o vídeo de fundo se repete até cobrir o trecho, e acompanha o corte', () {
    const g = GreenScreen(key: Color(0xFF00B140), similarity: .2, backdrop: 'b.mp4', length: Duration(seconds: 4));
    expect(g.loops(const Duration(seconds: 10)).map((d) => d.inSeconds), [4, 4, 2]);
    expect(g.loops(const Duration(seconds: 4)).map((d) => d.inSeconds), [4]);
    expect(g.withFill(const Color(0xFFFFFFFF)).loops(const Duration(seconds: 4)), isEmpty);
    const c = TimelineClip(
      id: 1,
      path: 'a.mp4',
      size: Size(100, 100),
      source: Duration(seconds: 10),
      end: Duration(seconds: 10),
      green: g,
    );
    final halves = const Timeline(clips: [c]).split(const Duration(seconds: 5), 2)!.clips;
    expect(halves.map((h) => h.green), [g, g]);
    expect(c.copyWith(green: () => null).green, isNull);
  });
}
