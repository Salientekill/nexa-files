import 'package:material_ui/material_ui.dart';

import '../../core/music_library.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import 'media_player.dart';
import 'video_controls.dart' show formatClock;
import '../widgets/line_icon.dart';

/// Músicas por artista ou por álbum (tags do sistema). Tocar um grupo vira a fila do player.
class MusicLibraryPage extends StatefulWidget {
  const MusicLibraryPage({super.key, required this.byAlbum});
  final bool byAlbum;

  @override
  State<MusicLibraryPage> createState() => _MusicLibraryPageState();
}

class _MusicLibraryPageState extends State<MusicLibraryPage> {
  late final _groups = loadMusicLibrary().then((t) => groupTracks(t, byAlbum: widget.byAlbum));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(widget.byAlbum ? l.musicAlbums : l.musicArtists)),
      body: FutureBuilder(
        future: _groups,
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState(icon: Icons.error_outline_rounded, title: l.musicEmpty, message: '${snap.error}');
          }
          final groups = snap.data;
          if (groups == null) return const Center(child: CircularProgressIndicator());
          if (groups.isEmpty) return EmptyState(icon: Icons.library_music_outlined, title: l.musicEmpty);
          return ListView.builder(
            itemCount: groups.length,
            itemBuilder: (context, i) {
              final (name, tracks) = groups[i];
              final label = name ?? l.musicUnknown;
              final artist = widget.byAlbum ? tracks.map((t) => t.artist).nonNulls.toSet() : const <String>{};
              return ListTile(
                leading: FileIcon(path: tracks.first.path, isDir: false),
                title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  [if (artist.length == 1) artist.first, l.musicSongs(tracks.length)].join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _TracksPage(title: label, tracks: tracks),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _TracksPage extends StatelessWidget {
  const _TracksPage({required this.title, required this.tracks});
  final String title;
  final List<Track> tracks;

  void _play(BuildContext context, int i) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MediaPlayer(path: tracks[i].path, queue: [for (final t in tracks) t.path]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _play(context, 0),
        icon: const LineIcon(Icons.play_arrow_rounded),
        label: Text(l.musicPlayAll),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: tracks.length,
        itemBuilder: (context, i) {
          final t = tracks[i];
          return ListTile(
            leading: FileIcon(path: t.path, isDir: false),
            title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              [?t.artist, if (t.ms > 0) formatClock(Duration(milliseconds: t.ms))].join(' • '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => _play(context, i),
          );
        },
      ),
    );
  }
}
