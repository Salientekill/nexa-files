import 'dart:io';

import 'analysis.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'insights.dart';
import 'storage_index.dart';

// WhatsApp comum e Business: os status já vistos (pasta oculta ".Statuses") e o que as conversas guardaram.

/// Pastas "Media" do WhatsApp comum e do Business sob [root], atuais e antigas. true: Business.
List<(String, bool)> whatsAppMedia(String root) => [
  for (final rel in messengerFolders)
    if (rel.contains('WhatsApp')) (rel.split('/').fold(root, joinPath), rel.contains('Business')),
];

// ---------------------------------------------------------------------------------------------
// Status

class StatusItem {
  const StatusItem(this.path, this.size, this.seen, {required this.video, required this.business});
  final String path;
  final int size;
  final DateTime seen; // quando chegou ao aparelho
  final bool video, business;
}

/// Os status que o WhatsApp guardou nos [roots], do mais novo ao mais antigo. Lê o disco na hora: a pasta muda o dia
/// todo e o índice pode estar atrasado.
Future<List<StatusItem>> readStatuses(Iterable<String> roots) async {
  final out = <StatusItem>[];
  for (final root in roots) {
    for (final (media, business) in whatsAppMedia(root)) {
      final dir = Directory(joinPath(media, '.Statuses'));
      if (!await dir.exists()) continue;
      try {
        await for (final f in dir.list(followLinks: false)) {
          if (f is! File) continue;
          final kind = FileKind.of(f.path);
          if (kind != FileKind.image && kind != FileKind.video) continue; // .nomedia e downloads pela metade
          final s = await f.stat();
          if (s.type != FileSystemEntityType.file || s.size == 0) continue; // sumiu durante a leitura
          out.add(StatusItem(f.path, s.size, s.modified, video: kind == FileKind.video, business: business));
        }
      } on FileSystemException {
        continue; // sem acesso a esta pasta: as outras ainda valem
      }
    }
  }
  return out..sort((a, b) => b.seen.compareTo(a.seen));
}

/// Quais dos [items] já têm cópia em [dir] (mesmo nome e tamanho).
Future<Set<String>> savedStatuses(Iterable<StatusItem> items, String dir) async {
  if (!await Directory(dir).exists()) return {};
  final out = <String>{};
  for (final i in items) {
    final s = await FileStat.stat(joinPath(dir, baseName(i.path)));
    if (s.type == FileSystemEntityType.file && s.size == i.size) out.add(i.path);
  }
  return out;
}

/// Copia os [items] para [dir]; os já salvos não se repetem. Devolve os caminhos das cópias novas.
Future<List<String>> saveStatuses(Iterable<StatusItem> items, String dir) async {
  await Directory(dir).create(recursive: true);
  final done = await savedStatuses(items, dir);
  final out = <String>[];
  for (final i in items) {
    if (done.contains(i.path)) continue;
    final target = await uniquePath(dir, baseName(i.path));
    final part = '$target.part'; // cópia interrompida não pode parecer um status salvo
    try {
      await File(i.path).copy(part);
      await File(part).rename(target);
    } on FileSystemException {
      try {
        await File(part).delete();
      } on FileSystemException {
        // não chegou a ser criado
      }
      rethrow;
    }
    out.add(target);
  }
  return out;
}

// ---------------------------------------------------------------------------------------------
// Faxina

enum WaKind { videos, photos, audios, stickers, documents, others }

/// Tipo da subpasta de "Media": os nomes são os mesmos em todos os idiomas ("WhatsApp Business Video"…).
WaKind waKindOf(String folder) {
  final n = folder.toLowerCase();
  if (n.contains('sticker') || n.contains('gif')) return WaKind.stickers;
  if (n.contains('video')) return WaKind.videos;
  if (n.contains('image') || n.contains('photo')) return WaKind.photos;
  if (n.contains('audio') || n.contains('voice')) return WaKind.audios;
  if (n.contains('document')) return WaKind.documents;
  return WaKind.others;
}

class WaShare {
  const WaShare(this.size, this.count, [this.sent = 0]);
  final int size, count, sent; // sent: quantos foram enviados por você
}

class WaReport {
  const WaReport(this.kinds, this.old, this.copies);
  final Map<WaKind, WaShare> kinds;
  final WaShare old; // sem alteração há mais de 1 ano
  final WaShare copies; // possíveis cópias, pelo tamanho

  int get size => kinds.values.fold(0, (s, k) => s + k.size);
}

/// Subpastas de "Media" em [root], sem os status: eles somem sozinhos.
Iterable<(IndexDir, String)> _folders(StorageIndex idx, String root) sync* {
  for (final (path, _) in whatsAppMedia(root)) {
    for (final d in idx.nodeAt(path)?.dirs ?? const <IndexDir>[]) {
      if (d.name != '.Statuses') yield (d, joinPath(path, d.name));
    }
  }
}

FileHits _hits(Iterable<(IndexDir, String)> dirs, bool Function(DirFiles f, int i) keep) {
  final out = HitsBuilder();
  void visit(IndexDir d, String p) {
    for (var i = 0; i < d.files.length; i++) {
      if (d.files.sizes[i] > 0 && keep(d.files, i)) out.add(d, p, i);
    }
    for (final c in d.dirs) {
      visit(c, joinPath(p, c.name));
    }
  }

  for (final (d, p) in dirs) {
    visit(d, p);
  }
  return out.done(FileHits.bySize);
}

FileHits waFiles(StorageIndex idx, String root, WaKind kind) =>
    _hits(_folders(idx, root).where((f) => waKindOf(f.$1.name) == kind), (_, _) => true);

/// Fotos e vídeos que chegaram (sem os enviados), mais novos primeiro.
FileHits waReceived(StorageIndex idx, String root) {
  final out = HitsBuilder();
  void visit(IndexDir d, String p) {
    if (d.name == 'Sent') return;
    for (var i = 0; i < d.files.length; i++) {
      final kind = d.files.kinds[i];
      if (d.files.sizes[i] > 0 && (kind == FileKind.image.index || kind == FileKind.video.index)) out.add(d, p, i);
    }
    for (final c in d.dirs) {
      visit(c, joinPath(p, c.name));
    }
  }

  for (final (d, p) in _folders(idx, root)) {
    if (const {WaKind.photos, WaKind.videos}.contains(waKindOf(d.name))) visit(d, p);
  }
  return out.done(FileHits.newest);
}

FileHits waOld(StorageIndex idx, String root, DateTime now) {
  final cutoff = now.subtract(const Duration(days: oldFileDays)).millisecondsSinceEpoch;
  return _hits(_folders(idx, root), (f, i) => f.mtimes[i] < cutoff);
}

/// Arquivos com o tamanho de algum outro do WhatsApp (comum e Business juntos): os que podem ser cópias.
Iterable<AnalysisItem> waSameSize(StorageIndex idx, String root) {
  final files = _hits(_folders(idx, root), (f, i) => f.sizes[i] >= dupeMinBytes);
  final count = <int, int>{};
  for (var k = 0; k < files.length; k++) {
    count[files.size(k)] = (count[files.size(k)] ?? 0) + 1;
  }
  return [
    for (var k = 0; k < files.length; k++)
      if (count[files.size(k)]! > 1) files.item(k),
  ];
}

WaReport waReport(StorageIndex idx, String root, DateTime now) {
  final kinds = <WaKind, WaShare>{};
  final bySize = <int, int>{};
  for (final (d, p) in _folders(idx, root)) {
    final kind = waKindOf(d.name);
    final before = kinds[kind] ?? const WaShare(0, 0);
    final files = _hits([(d, p)], (_, _) => true);
    final sent = d.dirs.where((c) => c.name.toLowerCase() == 'sent').fold(0, (n, c) => n + c.fileCount);
    if (files.isEmpty) continue;
    kinds[kind] = WaShare(before.size + files.totalBytes, before.count + files.length, before.sent + sent);
    for (var i = 0; i < files.length; i++) {
      final s = files.size(i);
      if (s >= dupeMinBytes) bySize[s] = (bySize[s] ?? 0) + 1;
    }
  }
  var bytes = 0, extra = 0;
  bySize.forEach((size, n) {
    bytes += size * (n - 1);
    extra += n - 1;
  });
  final old = waOld(idx, root, now);
  return WaReport(kinds, WaShare(old.totalBytes, old.length), WaShare(bytes, extra));
}
