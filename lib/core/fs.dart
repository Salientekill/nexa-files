import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'file_kinds.dart';
import '../l10n/l10n.dart';

final _sep = Platform.pathSeparator;

class FsEntry {
  const FsEntry({required this.path, required this.isDir, required this.size, required this.modified});

  final String path;
  final bool isDir;
  final int size;
  final DateTime modified;

  String get name => baseName(path);
  bool get hidden => name.startsWith('.');
  FileKind get kind => FileKind.of(path);
  String get ext => extensionOf(path);
}

/// Última barra, normal ou invertida. Sem RegExp: roda uma vez por arquivo em listas de um milhão.
int _lastSep(String s) {
  for (var i = s.length - 1; i >= 0; i--) {
    final c = s.codeUnitAt(i);
    if (c == 0x2F || c == 0x5C) return i;
  }
  return -1;
}

String baseName(String path) {
  final trimmed = path.length > 1 && (path.endsWith('/') || path.endsWith('\\'))
      ? path.substring(0, path.length - 1)
      : path;
  final i = _lastSep(trimmed);
  return i < 0 ? trimmed : trimmed.substring(i + 1);
}

String parentOf(String path) {
  final i = _lastSep(path);
  if (i <= 0) return path.substring(0, i + 1);
  final parent = path.substring(0, i);
  return parent.endsWith(':') ? '$parent$_sep' : parent; // "C:" -> "C:\"
}

String joinPath(String dir, String name) => dir.endsWith('/') || dir.endsWith('\\') ? '$dir$name' : '$dir$_sep$name';

/// true se [child] está dentro de [parent] (ou é ele). Ignora maiúsculas no Windows.
bool isWithin(String parent, String child) {
  String norm(String p) {
    // Resolve "." e ".." para que "/a/b/../../c" não passe por estar "dentro" de "/a/b".
    final out = <String>[];
    for (final part in p.replaceAll('\\', '/').split('/')) {
      if (part == '.' || (part.isEmpty && out.isNotEmpty)) continue;
      if (part == '..') {
        if (out.length > 1) out.removeLast();
        continue;
      }
      out.add(part);
    }
    final t = out.join('/');
    return Platform.isWindows ? t.toLowerCase() : t;
  }

  final p = norm(parent), c = norm(child);
  return c == p || c.startsWith('$p/');
}

/// [entries] sem os caminhos de "Ocultar da lista". Ignora maiúsculas e a barra final no Windows.
List<FsEntry> withoutHiddenPaths(List<FsEntry> entries, Iterable<String> hidden, {bool? ignoreCase}) {
  if (hidden.isEmpty) return entries;
  final fold = ignoreCase ?? Platform.isWindows;
  String key(String p) {
    final t = p.length > 1 && (p.endsWith('/') || p.endsWith('\\')) ? p.substring(0, p.length - 1) : p;
    return fold ? t.replaceAll('/', '\\').toLowerCase() : t;
  }

  final set = {for (final h in hidden) key(h)};
  return [
    for (final e in entries)
      if (!set.contains(key(e.path))) e,
  ];
}

/// Pasta mais funda que contém todos os [paths] (seleção de vários itens). Itens da mesma pasta -> ela.
String commonParent(List<String> paths) {
  if (paths.isEmpty) return '';
  var common = parentOf(paths.first);
  for (final p in paths.skip(1)) {
    while (!isWithin(common, parentOf(p)) && parentOf(common) != common) {
      common = parentOf(common);
    }
  }
  return common;
}

enum SortBy { name, size, date, type }

List<FsEntry> sortEntries(List<FsEntry> entries, SortBy by, {bool descending = false}) {
  // Chaves calculadas uma vez por item: nome/extensão dentro do comparador eram recalculados
  // O(n log n) vezes (pasta com 20 mil arquivos: ~0,8 s na thread da interface).
  final names = [for (final e in entries) e.name.toLowerCase()];
  final exts = by == SortBy.type ? [for (final e in entries) e.ext] : const <String>[];
  int cmp(int i, int j) {
    final a = entries[i], b = entries[j];
    if (a.isDir != b.isDir) return a.isDir ? -1 : 1; // pastas sempre primeiro
    final r = switch (by) {
      SortBy.name => 0,
      SortBy.size => a.size.compareTo(b.size),
      SortBy.date => a.modified.compareTo(b.modified),
      SortBy.type => exts[i].compareTo(exts[j]),
    };
    final res = r != 0 ? r : names[i].compareTo(names[j]);
    return descending ? -res : res;
  }

  final order = List.generate(entries.length, (i) => i)..sort(cmp);
  return [for (final i in order) entries[i]];
}

/// IDs de usuário do Android com pasta em /storage/emulated: 0 = principal, 10/11 = segundo espaço
/// (Xiaomi), 95/150 = Dual Messenger/Pasta Segura (Samsung), 128 = App Twin (Huawei), 999 = apps
/// duplicados (Xiaomi). O Android não deixa listar /storage/emulated, mas deixa abrir cada uma.
const androidUserIds = [0, 10, 11, 12, 95, 128, 150, 999];

Future<List<FsEntry>> listDirectory(String dir, {bool showHidden = false}) async {
  final norm = dir.endsWith('/') && dir.length > 1 ? dir.substring(0, dir.length - 1) : dir;
  if (Platform.isAndroid && norm == '/storage/emulated') {
    final found = await _probeUsers(norm);
    if (found.isNotEmpty) return found;
  }
  try {
    return await _list(dir, showHidden);
  } on FileSystemException {
    // /storage também é fechado: mostra o que dá para abrir (emulated e cartões SD/USB).
    if (!Platform.isAndroid || norm != '/storage') rethrow;
    final names = {'emulated', for (final v in await _sdVolumes()) baseName(v)};
    return [
      for (final n in names)
        if (await statEntry('/storage/$n') case final e? when e.isDir) e,
    ];
  }
}

/// Raízes de cartões SD/pendrives ("/storage/XXXX-XXXX"), do mesmo jeito que o app lista volumes.
Future<List<String>> Function() _sdVolumes = () async => const [];
set sdVolumeSource(Future<List<String>> Function() f) => _sdVolumes = f;

Future<List<FsEntry>> _probeUsers(String base) async {
  final out = <FsEntry>[];
  for (final id in androidUserIds) {
    final e = await statEntry('$base/$id');
    if (e != null && e.isDir) out.add(e);
  }
  return out;
}

// Lista e lê os stats num isolate, de uma vez: em Dart assíncrono cada item gerava mensagens na thread
// da interface (pasta com 20 mil arquivos: ~2,4 s de CPU na thread principal do Android).
Future<List<FsEntry>> _list(String dir, bool showHidden) => Isolate.run(() => _listSync(dir, showHidden));

List<FsEntry> _listSync(String dir, bool showHidden) {
  final out = <FsEntry>[];
  for (final e in Directory(dir).listSync(followLinks: false)) {
    try {
      final st = e.statSync();
      final entry = FsEntry(
        path: e.path,
        isDir: st.type == FileSystemEntityType.directory,
        size: st.type == FileSystemEntityType.directory ? 0 : st.size,
        modified: st.modified,
      );
      if (showHidden || !entry.hidden) out.add(entry);
    } on FileSystemException {
      // Item sem permissão de leitura: some da lista em vez de travar a pasta inteira.
    }
  }
  return out;
}

/// Itens de [dir] (sem descer), contados num isolate; [hidden]: conta os que começam com ".".
Future<int> countItems(String dir, {required bool hidden}) => Isolate.run(
  () => Directory(dir).listSync(followLinks: false).where((x) => hidden || !baseName(x.path).startsWith('.')).length,
);

Future<FsEntry?> statEntry(String path) async {
  final st = await FileStat.stat(path);
  if (st.type == FileSystemEntityType.notFound) return null;
  final isDir = st.type == FileSystemEntityType.directory;
  return FsEntry(path: path, isDir: isDir, size: isDir ? 0 : st.size, modified: st.modified);
}

/// Retorna a mensagem de erro, ou null se o nome é válido em Android e Windows.
String? validateName(String name) {
  final n = name.trim();
  if (n.isEmpty) return currentL10n.coreNameEmpty;
  if (n == '.' || n == '..') return currentL10n.coreNameInvalid;
  if (RegExp(r'[<>:"/\\|?*\x00-\x1F]').hasMatch(n)) return currentL10n.coreNameBadChars;
  if (n.endsWith('.') || n.endsWith(' ')) return currentL10n.coreNameTrailing;
  const reserved = {'CON', 'PRN', 'AUX', 'NUL', 'COM1', 'COM2', 'COM3', 'LPT1', 'LPT2', 'LPT3'};
  if (reserved.contains(n.split('.').first.toUpperCase())) return currentL10n.coreNameReserved;
  if (n.length > 255) return currentL10n.coreNameTooLong;
  return null;
}

/// Grava ao lado e troca: falha no meio (app fechado, disco cheio) não estraga o arquivo que já existe.
Future<void> writeAtomic(String path, List<int> bytes) async {
  // Trocar um link o transformaria num arquivo comum: grava no arquivo de verdade.
  final target = await FileSystemEntity.isLink(path) ? await File(path).resolveSymbolicLinks() : path;
  final tmp = File('$target.${DateTime.now().microsecondsSinceEpoch}.nexa-tmp');
  try {
    await tmp.create();
  } on FileSystemException {
    // Pasta onde só se pode alterar o que já existe: não há como gravar ao lado.
    return File(target).writeAsBytes(bytes, flush: true).then((_) {});
  }
  try {
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(target);
  } on Object {
    await tmp.delete().catchError((_) => tmp);
    rethrow;
  }
}

/// "foto.jpg" -> "foto (1).jpg" até achar um nome livre em [dir].
Future<String> uniquePath(String dir, String name) async {
  var candidate = joinPath(dir, name);
  if (await FileSystemEntity.type(candidate, followLinks: false) == FileSystemEntityType.notFound) {
    return candidate;
  }
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final ext = dot > 0 ? name.substring(dot) : '';
  for (var i = 1; ; i++) {
    candidate = joinPath(dir, '$stem ($i)$ext');
    if (await FileSystemEntity.type(candidate, followLinks: false) == FileSystemEntityType.notFound) {
      return candidate;
    }
  }
}

/// Como [uniquePath], mas já cria o arquivo vazio (exclusivo) e devolve o caminho. Entre achar o nome livre
/// e abrir para gravar, outro envio do mesmo nome ao mesmo tempo pegaria o mesmo caminho e os dois se
/// misturariam num arquivo só; com a criação exclusiva, o segundo passa para o próximo nome.
Future<String> claimUniquePath(String dir, String name) async {
  for (var attempt = 0; ; attempt++) {
    final path = await uniquePath(dir, name);
    try {
      await File(path).create(exclusive: true);
      return path;
    } on FileSystemException {
      // Ocupado agora há pouco: tenta o próximo. Outro erro (sem permissão) repetiria para sempre.
      if (attempt >= 20 || await FileSystemEntity.type(path, followLinks: false) == FileSystemEntityType.notFound) {
        rethrow;
      }
    }
  }
}

Future<String> createFolder(String dir, String name) async {
  final err = validateName(name);
  if (err != null) throw FileSystemException(err, name);
  final path = joinPath(dir, name.trim());
  if (await FileSystemEntity.type(path) != FileSystemEntityType.notFound) {
    throw FileSystemException(currentL10n.coreNameExists, path);
  }
  await Directory(path).create();
  return path;
}

Future<String> createTextFile(String dir, String name) async {
  final err = validateName(name);
  if (err != null) throw FileSystemException(err, name);
  final path = joinPath(dir, name.trim());
  if (await FileSystemEntity.type(path) != FileSystemEntityType.notFound) {
    throw FileSystemException(currentL10n.coreNameExists, path);
  }
  await File(path).create();
  return path;
}

Future<String> renameEntry(String path, String newName) async {
  final err = validateName(newName);
  if (err != null) throw FileSystemException(err, newName);
  final target = joinPath(parentOf(path), newName.trim());
  if (target == path) return path;
  // Windows e o armazenamento do Android não diferenciam maiúsculas: "Foto.jpg" -> "foto.jpg" acha o próprio
  // arquivo no destino. Só conta como repetido se for mesmo outro item.
  if (await FileSystemEntity.type(target) != FileSystemEntityType.notFound &&
      !(target.toLowerCase() == path.toLowerCase() && await FileSystemEntity.identical(path, target))) {
    throw FileSystemException(currentL10n.coreNameExists, target);
  }
  final type = await FileSystemEntity.type(path, followLinks: false);
  final renamed = type == FileSystemEntityType.directory
      ? await Directory(path).rename(target)
      : await File(path).rename(target);
  return renamed.path;
}

/// Soma recursiva de tamanho e quantidade de arquivos.
Future<(int bytes, int files)> measure(String path) async {
  final type = await FileSystemEntity.type(path, followLinks: false);
  if (type != FileSystemEntityType.directory) {
    return type == FileSystemEntityType.file ? (await File(path).length(), 1) : (0, 0);
  }
  // Num isolate: pasta com 100 mil arquivos geraria centenas de milhares de mensagens na interface.
  return Isolate.run(() => _measureSync(path));
}

(int, int) _measureSync(String root) {
  var bytes = 0, files = 0;
  final stack = [root];
  while (stack.isNotEmpty) {
    try {
      for (final e in Directory(stack.removeLast()).listSync(followLinks: false)) {
        if (e is Directory) {
          stack.add(e.path);
        } else if (e is File) {
          try {
            bytes += e.lengthSync();
            files++;
          } on FileSystemException {
            // Arquivo sem acesso: fica fora da soma.
          }
        }
      }
    } on FileSystemException {
      // Subpasta protegida: segue com o resto.
    }
  }
  return (bytes, files);
}

Future<void> deletePermanently(String path) async {
  final type = await FileSystemEntity.type(path, followLinks: false);
  if (type == FileSystemEntityType.directory) {
    await Directory(path).delete(recursive: true);
  } else if (type != FileSystemEntityType.notFound) {
    await File(path).delete();
  }
}

const vaultFolderName = '.NexaVault';
const trashFolderName = '.NexaTrash';

/// Pastas do app que nunca são expostas pela rede (Wi-Fi, FTP, Conectar a um aparelho):
/// o cofre (mesmo cifrado, apagar vault.json perderia tudo) e a lixeira (guarda o que o
/// usuário apagou e o índice para restaurar; não deve ser lida nem alterada de fora).
const networkBlockedFolders = {vaultFolderName, trashFolderName};

/// [name] é uma das [networkBlockedFolders] (sem diferenciar maiúsculas: Windows e FAT/exFAT).
bool isNetworkBlockedName(String name) {
  final lower = name.toLowerCase();
  return networkBlockedFolders.any((n) => n.toLowerCase() == lower);
}

/// Caminho relativo vindo da rede (Wi-Fi, FTP) -> absoluto dentro de [root], ou null se tentar sair dela
/// (por "..", unidade "C:" ou link/junção que aponta para fora).
String? resolveInside(String root, String rel) {
  final parts = rel.split(RegExp(r'[\\/]')).where((p) => p.isNotEmpty).toList();
  if (parts.any((p) => p == '..' || p == '.' || p.contains(':'))) return null;
  if (parts.any(isNetworkBlockedName)) return null;
  final full = parts.fold(root, joinPath);
  if (!isWithin(root, full)) return null;
  // Alvo ainda inexistente (upload, nova pasta): confere o ancestral existente mais próximo,
  // que pode ser um link para fora. followLinks:false para um link quebrado não passar por "novo".
  var probe = full;
  while (FileSystemEntity.typeSync(probe, followLinks: false) == FileSystemEntityType.notFound && probe != root) {
    probe = parentOf(probe);
  }
  try {
    final real = File(probe).resolveSymbolicLinksSync();
    if (!isWithin(File(root).resolveSymbolicLinksSync(), real)) return null;
  } on FileSystemException {
    return null;
  }
  return full;
}

/// Arquivos do mesmo tipo de [path] na mesma pasta, por nome (playlist de músicas da pasta).
Future<List<String>> siblingsOfKind(String path) async {
  final kind = FileKind.of(path);
  final all = sortEntries(await listDirectory(parentOf(path)), SortBy.name);
  final name = baseName(path); // compara por nome: o separador pode vir "/" ou "\"
  final list = [
    for (final e in all)
      if (!e.isDir && e.kind == kind) e.name == name ? path : e.path,
  ];
  return list.contains(path) ? list : [path]; // ex.: arquivo oculto aberto direto
}

/// Pasta oculta, ao lado do destino, com os downloads de servidores ainda incompletos.
const partialDownloadsDir = '.nexa-baixando';

/// Um download interrompido pode ser retomado por este tempo.
const partialDownloadDays = 7;

/// Grava [data] num nome livre em [dir] e devolve o caminho. Em falha, apaga o arquivo parcial.
Future<String> saveStream(String dir, String name, Stream<List<int>> data) async {
  final target = await claimUniquePath(dir, name);
  final out = File(target).openWrite();
  try {
    await out.addStream(data);
    await out.close();
    return target;
  } catch (_) {
    await out.close().catchError((_) {});
    await File(target).delete().catchError((_) => File(target));
    rethrow;
  }
}

var _tmpSeq = 0;

/// Grava JSON de forma atômica (temporário + rename). O temporário tem nome único, então
/// gravações simultâneas (UI e tarefa de segundo plano) não colidem.
Future<void> writeJsonAtomic(String path, Object? json) async {
  final tmp = File('$path.$pid.${_tmpSeq++}.tmp');
  try {
    await tmp.writeAsString(jsonEncode(json), flush: true);
    await tmp.rename(path);
  } on Object {
    await tmp.delete().catchError((_) => tmp); // disco cheio: não deixa um .tmp por gravação
    rethrow;
  }
}

/// JSON do arquivo, ou null se não existir ou estiver danificado.
Future<Object?> readJsonOrNull(String path) async {
  try {
    return jsonDecode(await File(path).readAsString());
  } on Object {
    return null;
  }
}
