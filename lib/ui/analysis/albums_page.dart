import 'package:material_ui/material_ui.dart';

import '../../core/albums.dart';
import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import 'items_page.dart';

// Funções de nível superior: a closure enviada ao isolate do índice captura só os parâmetros.
List<MediaAlbum> Function(StorageIndex) _albumsQuery(String root, FileKind kind, bool skipNomedia) =>
    (idx) => albumsOf(idx, root, kind, skipNomedia: skipNomedia);
List<AnalysisItem> Function(StorageIndex) _itemsQuery(String dir, FileKind kind) =>
    (idx) => albumItems(idx, dir, kind);

/// Fotos ou vídeos agrupados por pasta (álbuns), montados no isolate do índice.
class AlbumsPage extends StatefulWidget {
  const AlbumsPage({super.key, required this.root, required this.kind});
  final String root;
  final FileKind kind;

  @override
  State<AlbumsPage> createState() => _AlbumsPageState();
}

class _AlbumsPageState extends State<AlbumsPage> {
  late final Future<List<MediaAlbum>> _albums = StorageIndexService.instance.query(
    widget.root,
    _albumsQuery(widget.root, widget.kind, AppState.instance.settings.respectNomedia),
  );

  Future<void> _open(MediaAlbum a) async {
    final kind = widget.kind;
    final dir = a.path;
    final items = await StorageIndexService.instance.query(dir, _itemsQuery(dir, kind));
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ItemsPage.list(
          widget.root,
          AppState.instance.displayName(dir),
          kind == FileKind.image ? context.l10n.nImages(items.length) : context.l10n.nVideos(items.length),
          items,
          kind: kind,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.kind == FileKind.image ? context.l10n.analysisAlbumsImages : context.l10n.analysisAlbumsVideos,
        ),
      ),
      body: FutureBuilder<List<MediaAlbum>>(
        future: _albums,
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.error_outline_rounded,
              title: context.l10n.analysisAlbumsFailed,
              message: '${snap.error}',
            );
          }
          final albums = snap.data;
          if (albums == null) return const Center(child: CircularProgressIndicator());
          if (albums.isEmpty) {
            return EmptyState(icon: Icons.photo_album_outlined, title: context.l10n.analysisAlbumsEmpty);
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 180,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: .78,
            ),
            itemCount: albums.length,
            itemBuilder: (context, i) => _AlbumTile(albums[i], onTap: () => _open(albums[i])),
          );
        },
      ),
    );
  }
}

class _AlbumTile extends StatelessWidget {
  const _AlbumTile(this.album, {required this.onTap});
  final MediaAlbum album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => FileIcon(path: album.cover, isDir: false, size: c.maxWidth),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            baseName(album.path),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Text(
            '${formatCount(album.count)} • ${formatBytes(album.bytes)}',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
