import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path_provider/path_provider.dart';

import 'file_kinds.dart';
import 'fs.dart';

// Organizar Downloads: os arquivos soltos vão para pastas dentro da própria pasta de downloads. O que já está numa
// pasta não é tocado, nada é apagado nem trocado, e a última organização pode ser desfeita.

enum OrganizeBy { type, month, both }

enum OrganizeGroup { documents, images, installers, videos, music, archives, others }

typedef LooseFile = ({String path, int size, DateTime modified, OrganizeGroup group});

/// Um punhado de arquivos que vai para o mesmo lugar. [month] é o primeiro dia do mês, ou null por tipo.
class OrganizePart {
  OrganizePart(this.group, this.month, this.files);
  final OrganizeGroup? group;
  final DateTime? month;
  final List<LooseFile> files;

  int get size => files.fold(0, (s, f) => s + f.size);

  /// "Outros" fica onde está até a pessoa pedir: ali cai o que o app não conhece.
  bool get wanted => group != OrganizeGroup.others;
}

const _installers = {'apk', 'apks', 'xapk', 'apkm', 'exe', 'msi', 'deb', 'dmg'};

/// Download pela metade ou de uso de outro app: mudar de lugar o estragaria.
const _busy = {'part', 'crdownload', 'download', 'tmp', 'partial', 'opdownload', 'nexa-tmp', '!ut', 'aria2'};

OrganizeGroup groupOf(String path) {
  final ext = extensionOf(path);
  if (_installers.contains(ext)) return OrganizeGroup.installers;
  return switch (FileKind.of(path)) {
    FileKind.document => OrganizeGroup.documents,
    FileKind.image => OrganizeGroup.images,
    FileKind.video => OrganizeGroup.videos,
    FileKind.audio => OrganizeGroup.music,
    FileKind.archive => OrganizeGroup.archives,
    _ => const {'txt', 'csv', 'md', 'epub'}.contains(ext) ? OrganizeGroup.documents : OrganizeGroup.others,
  };
}

/// Os arquivos soltos em [dir], mais novos primeiro. Ficam de fora os que começam com ponto, os downloads pela metade,
/// os ocultos no app e os que mudaram há menos de um minuto.
Future<List<LooseFile>> looseFiles(String dir, {List<String> hidden = const [], DateTime? now}) => Isolate.run(() {
  final limit = (now ?? DateTime.now()).subtract(const Duration(minutes: 1));
  return [
    for (final (f, st) in looseEntries(dir, hidden))
      if (!st.modified.isAfter(limit)) (path: f.path, size: st.size, modified: st.modified, group: groupOf(f.path)),
  ]..sort((a, b) => b.modified.compareTo(a.modified));
});

/// Os arquivos soltos em [dir] que já terminaram de chegar, sem os ocultos.
List<(File, FileStat)> looseEntries(String dir, List<String> hidden) {
  final all = <String>{}, files = <File>[];
  for (final e in Directory(dir).listSync(followLinks: false)) {
    all.add(e.path);
    final name = baseName(e.path);
    if (e is! File || name.startsWith('.') || _busy.contains(extensionOf(e.path)) || hidden.contains(e.path)) continue;
    files.add(e);
  }
  return [
    for (final f in files)
      // "filme.mp4" com um "filme.mp4.part" ao lado ainda está chegando.
      if (!_busy.any((b) => all.contains('${f.path}.$b'))) (f, f.statSync()),
  ];
}

/// Divide [files] conforme [by]. Por tipo, na ordem de [OrganizeGroup]; por mês, do mais novo ao mais velho.
List<OrganizePart> organizeParts(List<LooseFile> files, OrganizeBy by) {
  if (by == OrganizeBy.month) {
    final months = <DateTime, List<LooseFile>>{};
    for (final f in files) {
      (months[DateTime(f.modified.year, f.modified.month)] ??= []).add(f);
    }
    return [for (final m in months.keys.toList()..sort((a, b) => b.compareTo(a))) OrganizePart(null, m, months[m]!)];
  }
  return [
    for (final g in OrganizeGroup.values)
      if (files.where((f) => f.group == g).toList() case final own when own.isNotEmpty) OrganizePart(g, null, own),
  ];
}

String monthFolder(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}';

/// Para onde vai cada arquivo: caminho -> pasta. [name] dá o nome da pasta de cada tipo.
Map<String, String> organizeTargets(
  String dir,
  Iterable<LooseFile> files,
  OrganizeBy by,
  String Function(OrganizeGroup) name,
) => {
  for (final f in files)
    f.path: switch (by) {
      OrganizeBy.type => joinPath(dir, name(f.group)),
      OrganizeBy.month => joinPath(dir, monthFolder(f.modified)),
      OrganizeBy.both => joinPath(joinPath(dir, name(f.group)), monthFolder(f.modified)),
    },
};

typedef Organized = ({Map<String, String> moves, int failed});

/// Move cada arquivo de [targets]. Uma pasta que já existe com outra caixa ("documentos") é aproveitada; um nome já
/// ocupado vira "nome (1)".
Future<Organized> organizeFiles(Map<String, String> targets) => Isolate.run(() {
  final moves = <String, String>{}, made = <String, String>{};
  var failed = 0;
  for (final MapEntry(key: from, value: dir) in targets.entries) {
    try {
      final to = _free(made[dir] ??= _folder(dir), baseName(from));
      File(from).renameSync(to);
      moves[from] = to;
    } on FileSystemException {
      failed++;
    }
  }
  return (moves: moves, failed: failed);
});

/// Um nome livre em [dir]: renomear por cima de um arquivo o apagaria.
String _free(String dir, String name) {
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name, ext = dot > 0 ? name.substring(dot) : '';
  for (var i = 0; ; i++) {
    final path = joinPath(dir, i == 0 ? name : '$stem ($i)$ext');
    if (FileSystemEntity.typeSync(path, followLinks: false) == FileSystemEntityType.notFound) return path;
  }
}

String _folder(String dir) {
  final parent = parentOf(dir), name = baseName(dir).toLowerCase();
  final base = Directory(parent).existsSync() ? parent : _folder(parent);
  for (final e in Directory(base).listSync(followLinks: false)) {
    if (e is Directory && baseName(e.path).toLowerCase() == name) return e.path;
  }
  final made = joinPath(base, baseName(dir));
  Directory(made).createSync();
  return made;
}

/// Põe tudo de volta e tira as pastas que ficaram vazias. O que a pessoa já mudou de lugar ou apagou fica como está.
Future<Organized> undoOrganize(Map<String, String> moves) => Isolate.run(() {
  final back = <String, String>{}, dirs = <String>{};
  var failed = 0;
  for (final MapEntry(key: from, value: to) in moves.entries) {
    dirs
      ..add(parentOf(to))
      ..add(parentOf(parentOf(to)));
    if (!File(to).existsSync()) {
      failed++;
      continue;
    }
    try {
      final home = _free(parentOf(from), baseName(from));
      File(to).renameSync(home);
      back[to] = home;
    } on FileSystemException {
      failed++;
    }
  }
  final roots = {for (final f in moves.keys) parentOf(f)};
  for (final d in dirs.toList()..sort((a, b) => b.length.compareTo(a.length))) {
    // Só dentro da pasta organizada, e só as vazias (sem recursive, o sistema recusa as outras).
    if (!roots.any((r) => r != d && isWithin(r, d))) continue;
    try {
      Directory(d).deleteSync();
    } on FileSystemException {
      // tem coisa dentro: fica
    }
  }
  return (moves: back, failed: failed);
});

/// A última organização, para poder desfazer mesmo depois de fechar o app.
abstract final class OrganizeLog {
  static Future<File> _file() async => File(joinPath((await getApplicationSupportDirectory()).path, 'organizar.json'));

  static Future<Map<String, String>> load() async {
    try {
      final j = jsonDecode(await (await _file()).readAsString()) as Map<String, dynamic>;
      return j.map((k, v) => MapEntry(k, v as String));
    } on Object {
      return const {}; // nada organizado ainda
    }
  }

  static Future<void> save(Map<String, String> moves) async => writeJsonAtomic((await _file()).path, moves);
}
