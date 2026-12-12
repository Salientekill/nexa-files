import 'analysis.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'storage_index.dart';

/// Pasta com fotos (ou vídeos) diretamente dentro dela, como um álbum de galeria.
class MediaAlbum {
  const MediaAlbum(this.path, this.count, this.bytes, this.cover, this.newest);
  final String path;
  final int count;
  final int bytes;
  final String cover; // arquivo mais recente
  final DateTime newest;
}

/// Álbuns de [kind] sob [path], pelo índice (nada de varrer o disco). Mais recentes primeiro.
/// [skipNomedia]: como nas galerias, pastas com .nomedia (e as de dentro) ficam de fora.
List<MediaAlbum> albumsOf(StorageIndex idx, String path, FileKind kind, {bool skipNomedia = false}) {
  final start = idx.nodeAt(path);
  if (start == null || (skipNomedia && start.hasNomedia)) return const [];
  final out = <MediaAlbum>[];
  void visit(IndexDir d, String dirPath) {
    var count = 0, bytes = 0, newest = -1, cover = -1;
    for (var i = 0; i < d.files.length; i++) {
      if (d.files.kinds[i] != kind.index) continue;
      count++;
      bytes += d.files.sizes[i];
      if (d.files.mtimes[i] > newest) (newest, cover) = (d.files.mtimes[i], i);
    }
    if (count > 0) {
      final when = DateTime.fromMillisecondsSinceEpoch(newest);
      out.add(MediaAlbum(dirPath, count, bytes, joinPath(dirPath, d.files.name(cover)), when));
    }
    for (final c in d.dirs) {
      if (!skipNomedia || !c.hasNomedia) visit(c, joinPath(dirPath, c.name));
    }
  }

  visit(start, path);
  return out..sort((a, b) => b.newest.compareTo(a.newest));
}

/// Arquivos de [kind] diretamente em [dir] (o conteúdo de um álbum), mais recentes primeiro.
List<AnalysisItem> albumItems(StorageIndex idx, String dir, FileKind kind) {
  final d = idx.nodeAt(dir);
  if (d == null) return const [];
  return [
    for (var i = 0; i < d.files.length; i++)
      if (d.files.kinds[i] == kind.index)
        AnalysisItem(
          path: joinPath(dir, d.files.name(i)),
          size: d.files.sizes[i],
          modified: DateTime.fromMillisecondsSinceEpoch(d.files.mtimes[i]),
        ),
  ]..sort((a, b) => b.modified!.compareTo(a.modified!));
}
