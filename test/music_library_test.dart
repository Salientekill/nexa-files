import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/music_library.dart';

Track _t(String title, {String? artist, String? album, int track = 0}) =>
    (path: '/m/$title.mp3', title: title, artist: artist, album: album, track: track, ms: 0);

void main() {
  final tracks = [
    _t('Zeta', artist: 'banda', album: 'Disco', track: 2),
    _t('Alfa', artist: 'Banda', album: 'Disco', track: 1001), // disco 1, faixa 1: depois das do disco 0
    _t('Meio', artist: 'Banda', album: 'Disco', track: 1),
    _t('Solta'),
    _t('Outra', artist: 'Ana'),
  ];

  test('álbum em ordem de disco e faixa; sem tag fica por último', () {
    final g = groupTracks(tracks, byAlbum: true);
    expect(g.map((e) => e.$1), ['Disco', null]);
    expect(g.first.$2.map((t) => t.title), ['Meio', 'Zeta', 'Alfa']);
  });

  test('artista em ordem alfabética, sem diferenciar maiúsculas', () {
    final g = groupTracks(tracks, byAlbum: false);
    expect(g.map((e) => e.$1), ['Ana', 'banda', null], reason: 'Banda e banda são o mesmo artista');
    expect(g[1].$2.map((t) => t.title), ['Alfa', 'Meio', 'Zeta']);
  });
}
