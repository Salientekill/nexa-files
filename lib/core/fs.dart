import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

import 'file_kinds.dart';
import 'saf.dart';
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

/// Chave para ordenar nomes como as pessoas leem: "nota_2" antes de "nota_10". Cada número vira "0", a quantidade de
/// algarismos e os algarismos, então comparar as chaves como texto já compara os números.
String naturalKey(String name) => name.toLowerCase().replaceAllMapped(_digits, (m) {
  final n = m[1]!;
  return '0${String.fromCharCode(n.length)}$n';
});
final _digits = RegExp('0*([0-9]+)');

/// Compara dois nomes na ordem natural; iguais por essa regra ("01" e "1") desempatam pelo texto.
int compareNames(String a, String b) {
  final r = naturalKey(a).compareTo(naturalKey(b));
  return r != 0 ? r : a.compareTo(b);
}

List<FsEntry> sortEntries(List<FsEntry> entries, SortBy by, {bool descending = false}) {
  // Chaves calculadas uma vez por item: nome/extensão dentro do comparador eram recalculados
  // O(n log n) vezes (pasta com 20 mil arquivos: ~0,8 s na thread da interface).
  final names = [for (final e in entries) naturalKey(e.name)];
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
    final byName = r != 0 ? r : names[i].compareTo(names[j]);
    final res = byName != 0 ? byName : a.name.compareTo(b.name);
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
  if (await safList(norm, showHidden: showHidden) case final saf?) return saf;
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

/// Dados de [path] (segue links), ou null se não existe. Funciona também em Android/data|obb liberada pelo SAF.
Future<FsEntry?> statEntry(String path) async {
  if (await safDoc(path) case final doc?) return safStat(doc, path);
  final st = await FileStat.stat(path);
  if (st.type == FileSystemEntityType.notFound) return null;
  final isDir = st.type == FileSystemEntityType.directory;
  return FsEntry(path: path, isDir: isDir, size: isDir ? 0 : st.size, modified: st.modified);
}

/// Como [statEntry], mas só para arquivo que dá para ler: pasta, pipe e socket dão null.
Future<FsEntry?> statFile(String path) async {
  if (await safDoc(path) == null && !await File(path).exists()) return null;
  final e = await statEntry(path);
  return e == null || e.isDir ? null : e;
}

/// Conteúdo de [path] a partir de [start], também em Android/data|obb liberada pelo SAF (onde File não abre nada).
Future<Stream<List<int>>> openFile(String path, [int start = 0]) async {
  if (await safDoc(path) case final doc?) return safOpenRead(doc, path, start);
  return File(path).openRead(start);
}

/// Retorna a mensagem de erro, ou null se o nome é válido em Android e Windows.
String? validateName(String name) {
  final n = name.trim();
  if (n.isEmpty) return currentL10n.coreNameEmpty;
  if (n == '.' || n == '..') return currentL10n.coreNameInvalid;
  if (RegExp(r'[<>:"/\\|?*\x00-\x1F]').hasMatch(n)) return currentL10n.coreNameBadChars;
  if (n.endsWith('.') || n.endsWith(' ')) return currentL10n.coreNameTrailing;
  if (_reservedNames.contains(n.split('.').first.toUpperCase())) return currentL10n.coreNameReserved;
  // Windows conta 255 caracteres (UTF-16); ext4, f2fs e o armazenamento do Android contam 255 bytes (UTF-8):
  // "ç" e "ã" valem 2 bytes, emoji 4. Nome que passava aqui falhava no rename com um erro do sistema.
  if ((Platform.isWindows ? n.length : utf8.encode(n).length) > 255) return currentL10n.coreNameTooLong;
  return null;
}

/// Nomes de dispositivo do Windows, também com extensão ("NUL.txt"). Lista da Microsoft ("Naming Files,
/// Paths, and Namespaces"): COM1–9 e LPT1–9, mais os sobrescritos ¹²³, que o Windows lê como dígitos.
final _reservedNames = {
  'CON', 'PRN', 'AUX', 'NUL', //
  for (final port in ['COM', 'LPT'])
    for (final d in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '¹', '²', '³']) '$port$d',
};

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
    // O temporário nasce com as permissões padrão (0644): sem isto, salvar um script perdia o "executável" e
    // salvar um arquivo privado (0600, ex.: chave, .env) o deixava legível por todos os usuários do PC.
    await tmp.writeAsBytes(bytes, flush: true);
    // Depois de gravar: copiar antes deixava o temporário somente leitura (0444) e a gravação falhava.
    if (await File(target).exists()) copyPermissions(target, tmp.path);
    await tmp.rename(target);
  } on Object {
    await tmp.delete().catchError((_) => tmp);
    rethrow;
  }
}

/// "foto.jpg" -> "foto (1).jpg" até achar um nome livre em [dir].
Future<String> uniquePath(String dir, String name) async {
  var candidate = joinPath(dir, name);
  if (await entryType(candidate) == FileSystemEntityType.notFound) return candidate;
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final ext = dot > 0 ? name.substring(dot) : '';
  for (var i = 1; ; i++) {
    candidate = joinPath(dir, '$stem ($i)$ext');
    if (await entryType(candidate) == FileSystemEntityType.notFound) return candidate;
  }
}

/// Tipo de [path] sem seguir links. Em Android/data|obb liberada pelo SAF pergunta ao SAF: lá o stat comum diz
/// "não existe" para tudo, e quem confia nele cria "nome (1)" ou ignora o "pular"/"substituir".
Future<FileSystemEntityType> entryType(String path) async {
  if (await safDoc(path) case final doc?) return safType(doc, path);
  return FileSystemEntity.type(path, followLinks: false);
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

Future<String> createFolder(String dir, String name) => _createEntry(dir, name, folder: true);

Future<String> createTextFile(String dir, String name) => _createEntry(dir, name, folder: false);

Future<String> _createEntry(String dir, String name, {required bool folder}) async {
  final err = validateName(name);
  if (err != null) throw FileSystemException(err, name);
  final path = joinPath(dir, name.trim());
  // No SAF o Android criaria "nome (1)" sem avisar, e o caminho devolvido apontaria para outro item.
  if (await entryType(path) != FileSystemEntityType.notFound) {
    throw FileSystemException(currentL10n.coreNameExists, path);
  }
  if (await safDoc(dir) case final parent?) {
    await safCreate(parent, path, name.trim(), dir: folder);
  } else if (folder) {
    await Directory(path).create();
  } else {
    await File(path).create();
  }
  return path;
}

Future<String> renameEntry(String path, String newName) async {
  final err = validateName(newName);
  if (err != null) throw FileSystemException(err, newName);
  final target = joinPath(parentOf(path), newName.trim());
  if (target == path) return path;
  if (await safDoc(path) case final doc?) {
    // Só maiúsculas/minúsculas mudando é o próprio item; outro item com o nome faria o Android usar "nome (1)".
    if (target.toLowerCase() != path.toLowerCase() && await entryType(target) != FileSystemEntityType.notFound) {
      throw FileSystemException(currentL10n.coreNameExists, target);
    }
    await safRename(doc, path, newName.trim());
    return target;
  }
  // Windows e o armazenamento do Android não diferenciam maiúsculas: "Foto.jpg" -> "foto.jpg" acha o próprio
  // arquivo no destino. Só conta como repetido se for mesmo outro item.
  if (await FileSystemEntity.type(target) != FileSystemEntityType.notFound &&
      !(target.toLowerCase() == path.toLowerCase() && await FileSystemEntity.identical(path, target))) {
    throw FileSystemException(currentL10n.coreNameExists, target);
  }
  return renameAny(path, target);
}

/// Renomeia/move [from] para [to] no mesmo volume, seja arquivo, pasta ou link. File.rename e File.delete
/// seguem o link para decidir o tipo: num link para pasta davam "Is a directory" e num link quebrado
/// "No such file", e o item não podia ser renomeado, movido nem apagado.
Future<String> renameAny(String from, String to) async {
  final renamed = switch (await FileSystemEntity.type(from, followLinks: false)) {
    FileSystemEntityType.directory => await Directory(from).rename(to),
    FileSystemEntityType.link => await Link(from).rename(to),
    _ => await File(from).rename(to),
  };
  return renamed.path;
}

typedef _ChmodC = Int32 Function(Pointer<Utf8>, Uint32);
typedef _ChmodDart = int Function(Pointer<Utf8>, int);
final _chmod = Platform.isLinux ? DynamicLibrary.process().lookupFunction<_ChmodC, _ChmodDart>('chmod') : null;

/// Linux: dá a [to] as permissões (rwx de dono, grupo e outros) de [from]. Arquivo novo nasce 0644 pelo umask:
/// copiar ou salvar por cima sem isto tirava o "executável" de scripts e expunha arquivos 0600 aos outros
/// usuários. Sem setuid/setgid de propósito. Em outros sistemas (e se falhar) não faz nada: é melhor esforço.
void copyPermissions(String from, String to) {
  final chmod = _chmod;
  if (chmod == null) return;
  final FileStat st;
  try {
    st = FileStat.statSync(from);
  } on FileSystemException {
    return;
  }
  if (st.type == FileSystemEntityType.notFound) return;
  final mode = st.mode & 0x1FF; // 0777
  final c = to.toNativeUtf8();
  try {
    chmod(c, mode);
  } finally {
    malloc.free(c);
  }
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
  if (await safDoc(path) case final doc?) return safDelete(doc, path);
  final type = await FileSystemEntity.type(path, followLinks: false);
  if (type == FileSystemEntityType.directory) {
    await Directory(path).delete(recursive: true);
  } else if (type == FileSystemEntityType.link) {
    await Link(path).delete(); // só o link: File.delete falhava em link para pasta ou quebrado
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

final _ignorable = RegExp(r'\p{Default_Ignorable_Code_Point}', unicode: true);
final _trailing = RegExp(r'[. ]+$');

/// [name] abre uma das [networkBlockedFolders]? Compara como os sistemas de arquivos, que aceitam outras grafias
/// para a mesma pasta: maiúsculas, caracteres invisíveis e "ſ" por "s" (armazenamento do Android), ponto ou espaço no
/// fim (Windows e FAT/exFAT).
bool isNetworkBlockedName(String name) {
  final plain = name.replaceAll(_ignorable, '').replaceAll(_trailing, '').toLowerCase().replaceAll('ſ', 's');
  return networkBlockedFolders.any((n) => n.toLowerCase() == plain);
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
  // Raiz dentro de Android/data|obb: o File não a enxerga, então não há link comum para conferir, e só o SAF (que
  // não segue links nem sai da pasta liberada) consegue abrir algo dali.
  if (probe == root && safDocId(root) != null && FileSystemEntity.typeSync(root) == FileSystemEntityType.notFound) {
    return full;
  }
  try {
    final real = File(probe).resolveSymbolicLinksSync();
    final realRoot = File(root).resolveSymbolicLinksSync();
    if (!isWithin(realRoot, real)) return null;
    // O caminho de verdade também: um link, ou o nome curto do Windows ("NEXAVA~1"), chega ao cofre com outro nome.
    if (real.substring(realRoot.length).split(RegExp(r'[\\/]')).any(isNetworkBlockedName)) return null;
  } on FileSystemException {
    return null;
  }
  return full;
}

/// Arquivos do mesmo tipo de [path] na mesma pasta, por nome (playlist de músicas da pasta).
Future<List<String>> siblingsOfKind(String path) async {
  final kind = FileKind.ofFile(path);
  if (kind == FileKind.other) return [path]; // ex.: playlist .m3u8; a pasta não é uma fila dela
  final all = sortEntries(await listDirectory(parentOf(path)), SortBy.name);
  final name = baseName(path); // compara por nome: o separador pode vir "/" ou "\"
  final list = [
    for (final e in all)
      if (!e.isDir && FileKind.ofFile(e.path) == kind) e.name == name ? path : e.path,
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
