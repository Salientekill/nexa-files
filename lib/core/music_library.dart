import 'dart:io';

import 'package:flutter/services.dart';

typedef Track = ({String path, String title, String? artist, String? album, int track, int ms});

const _apps = MethodChannel('nexa/apps');

/// Biblioteca de músicas com tags, lida do MediaStore do Android (instantâneo, já indexado pelo sistema).
// shortcut: no Windows/Linux não há índice do sistema; ler as tags de cada arquivo se alguém pedir.
bool get musicLibrarySupported => Platform.isAndroid;

Future<List<Track>> loadMusicLibrary() async {
  final raw = await _apps.invokeListMethod<Map<Object?, Object?>>('musicLibrary') ?? const [];
  String? tag(Object? v) => v is String && v.trim().isNotEmpty && v != '<unknown>' ? v.trim() : null;
  return [
    for (final m in raw)
      (
        path: m['path']! as String,
        title: tag(m['title']) ?? (m['path']! as String).split('/').last,
        artist: tag(m['artist']),
        album: tag(m['album']),
        track: (m['track'] as num?)?.toInt() ?? 0,
        ms: (m['ms'] as num?)?.toInt() ?? 0,
      ),
  ];
}

/// Agrupa por artista ou álbum, sem diferenciar maiúsculas (null = sem a tag, fica por último).
/// Álbum em ordem de disco e faixa; artista por título.
List<(String?, List<Track>)> groupTracks(List<Track> tracks, {required bool byAlbum}) {
  final groups = <String?, (String?, List<Track>)>{}; // chave em minúsculas -> (nome como veio primeiro, faixas)
  for (final t in tracks) {
    final name = byAlbum ? t.album : t.artist;
    (groups[name?.toLowerCase()] ??= (name, [])).$2.add(t);
  }
  for (final (_, list) in groups.values) {
    list.sort(
      byAlbum
          ? (a, b) => a.track != b.track
                ? a.track.compareTo(b.track)
                : a.title.compareTo(b.title) // disco*1000 + faixa
          : (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
  }
  final keys = groups.keys.toList()..sort((a, b) => a == null ? 1 : (b == null ? -1 : a.compareTo(b)));
  return [for (final k in keys) groups[k]!];
}
