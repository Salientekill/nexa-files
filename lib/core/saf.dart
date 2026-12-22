import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'fs.dart';
import 'platform_bridge.dart';

// Android/data e Android/obb no Android 11+: só pelo seletor de pastas do sistema (SAF), como o ZArchiver faz sem
// root/Shizuku. O usuário libera a pasta (ou a de um app) uma vez; a permissão fica guardada. Ponte: SafBridge.kt.

const _channel = MethodChannel('nexa/saf');

// Armazenamento principal ou cartão ("/storage/ABCD-1234") + Android/data|obb + o resto.
final _restricted = RegExp(
  r'^(?:/storage/emulated/0|/sdcard|/storage/([0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}))/(Android/(?:data|obb))((?:/[^/]+)*)/?$',
);

/// Id de documento do armazenamento externo para [path] ("primary:Android/data/pacote"), ou null se [path] não
/// estiver em Android/data ou Android/obb.
String? safDocId(String path) {
  final m = _restricted.firstMatch(path);
  if (m == null) return null;
  return '${m[1] ?? 'primary'}:${m[2]}${m[3]}';
}

/// Id da pasta do app que contém [path] ("primary:Android/data/pacote"); na raiz, a própria Android/data|obb.
String? safAppDocId(String path) {
  final id = safDocId(path);
  if (id == null) return null;
  final parts = id.split('/');
  return parts.take(3).join('/');
}

/// [path] é a própria Android/data ou Android/obb.
bool isSafRoot(String path) => safDocId(path)?.split('/').length == 2;

/// A pasta liberada (dentre [grants]) que cobre [docId], ou null.
String? treeCovering(String docId, Iterable<String> grants) {
  for (final g in grants) {
    if (docId == g || docId.startsWith('$g/')) return g;
  }
  return null;
}

int _sdk = 0;
List<String> _grants = const [];
var _loaded = false;
var _forceAndroid = false;

/// Testes: finge um Android [sdk] com as pastas [grants] liberadas (null volta ao normal).
@visibleForTesting
void debugSafState({int sdk = 30, List<String>? grants}) {
  _forceAndroid = grants != null;
  _sdk = sdk;
  _grants = grants ?? const [];
  _loaded = grants != null;
}

Future<void> _load({bool force = false}) async {
  if (_forceAndroid || (_loaded && !force)) return;
  _sdk = await androidSdkInt();
  if (_sdk >= 30) _grants = await _channel.invokeListMethod<String>('grants') ?? const [];
  _loaded = true;
}

/// [path] só dá para usar pelo SAF (Android 11+ em Android/data|obb).
Future<bool> needsSaf(String path) async {
  if (!(Platform.isAndroid || _forceAndroid) || safDocId(path) == null) return false;
  await _load();
  return _sdk >= 30;
}

/// Pasta protegida e ainda sem permissão (síncrono, para a tela; vale depois da primeira listagem).
bool safLocked(String path) {
  final id = safDocId(path);
  return _loaded && _sdk >= 30 && id != null && treeCovering(id, _grants) == null;
}

/// (pasta liberada, documento) de [path], ou null se não for SAF ou ainda não houver permissão.
Future<(String, String)?> safDoc(String path) async {
  if (!await needsSaf(path)) return null;
  final id = safDocId(path)!;
  final tree = treeCovering(id, _grants);
  return tree == null ? null : (tree, id);
}

Never _fail(PlatformException e, String path) => throw FileSystemException(e.message ?? e.code, path);

/// Abre o seletor do sistema em [path] (pasta do app, ou Android/data|obb na raiz). true se agora há acesso a [path].
Future<bool> requestSafAccess(String path) async {
  final start = isSafRoot(path) ? safDocId(path) : safAppDocId(path);
  if (start == null) return false;
  try {
    await _channel.invokeMethod<String>('request', {'doc': start});
  } on PlatformException catch (e) {
    _fail(e, path);
  }
  await _load(force: true);
  return !safLocked(path);
}

/// Itens de [dir] se ele for Android/data|obb (ou algo dentro) no Android 11+; null nos outros casos.
/// Sem permissão: na raiz, as pastas dos apps instalados (como o ZArchiver); mais fundo, lista normal (a pasta do
/// próprio app abre assim) e, se o Android barrar, o erro de sempre.
Future<List<FsEntry>?> safList(String dir, {required bool showHidden}) async {
  if (!await needsSaf(dir)) return null;
  await _load(force: true); // pode ter sido liberada ou revogada fora do app
  final doc = await safDoc(dir);
  if (doc == null) return isSafRoot(dir) ? _appFolders(dir) : null;
  try {
    final raw = await _channel.invokeListMethod<Map>('list', {'tree': doc.$1, 'doc': doc.$2}) ?? const [];
    return [
      for (final m in raw)
        if (showHidden || !(m['name'] as String).startsWith('.')) _entry(joinPath(dir, m['name'] as String), m),
    ];
  } on PlatformException catch (e) {
    _fail(e, dir);
  }
}

FsEntry _entry(String path, Map m) => FsEntry(
  path: path,
  isDir: m['dir'] as bool,
  size: m['dir'] as bool ? 0 : (m['size'] as num).toInt(),
  modified: DateTime.fromMillisecondsSinceEpoch((m['modified'] as num).toInt()),
);

// Pastas dos apps instalados que existem em [root] (como o ZArchiver: pacote e ícone do app). O Android não deixa ver
// a data delas sem permissão.
Future<List<FsEntry>> _appFolders(String root) async {
  final packages = await _channel.invokeListMethod<String>('appFolders', {'root': root}) ?? const [];
  final now = DateTime.now();
  return [for (final p in packages) FsEntry(path: joinPath(root, p), isDir: true, size: 0, modified: now)];
}

Future<T> _call<T>(String method, String path, Map<String, Object?> args) async {
  try {
    return await _channel.invokeMethod<T>(method, args) as T;
  } on PlatformException catch (e) {
    _fail(e, path);
  }
}

Future<void> safDelete((String, String) doc, String path) =>
    _call<void>('delete', path, {'tree': doc.$1, 'doc': doc.$2});

Future<void> safRename((String, String) doc, String path, String name) =>
    _call<String?>('rename', path, {'tree': doc.$1, 'doc': doc.$2, 'name': name});

/// Cria [name] (pasta se [dir]) dentro da pasta [parent].
Future<void> safCreate((String, String) parent, String path, String name, {required bool dir}) =>
    _call<String?>('create', path, {'tree': parent.$1, 'doc': parent.$2, 'name': name, 'dir': dir});

/// Copia o item SAF [doc] para [dest] (caminho comum, ainda livre). Devolve os bytes copiados.
Future<int> safCopyOut((String, String) doc, String path, String dest) async =>
    (await _call<num?>('copyOut', path, {'tree': doc.$1, 'doc': doc.$2, 'dest': dest}) ?? 0).toInt();

/// Copia [src] (caminho comum) para dentro da pasta SAF [parent] como [name]. Devolve os bytes copiados.
Future<int> safCopyIn((String, String) parent, String src, String name) async =>
    (await _call<num?>('copyIn', src, {'tree': parent.$1, 'doc': parent.$2, 'src': src, 'name': name}) ?? 0).toInt();

/// Dados de um item SAF, ou null se não existe (o stat comum diz "não existe" para tudo em Android/data|obb).
Future<FsEntry?> safStat((String, String) doc, String path) async {
  final m = await _call<Map?>('stat', path, {'tree': doc.$1, 'doc': doc.$2});
  return m == null ? null : _entry(path, m);
}

Future<FileSystemEntityType> safType((String, String) doc, String path) async => switch (await safStat(doc, path)) {
  null => FileSystemEntityType.notFound,
  FsEntry(isDir: true) => FileSystemEntityType.directory,
  _ => FileSystemEntityType.file,
};

/// Tamanho de cada pedaço lido por [safOpenRead].
const safChunk = 512 * 1024;

/// Lê o arquivo SAF aos pedaços, a partir de [start], sem cópia temporária. Cada pedaço abre e fecha o arquivo do lado
/// do Android: se quem lê desistir no meio, não sobra nada aberto. Pausar o stream pausa a leitura.
Stream<List<int>> safOpenRead((String, String) doc, String path, [int start = 0]) async* {
  for (var at = start; ;) {
    final bytes = await _call<Uint8List>('read', path, {
      'tree': doc.$1,
      'doc': doc.$2,
      'offset': at,
      'length': safChunk,
    });
    if (bytes.isNotEmpty) yield bytes;
    if (bytes.length < safChunk) return; // o lado Android só devolve menos no fim do arquivo
    at += bytes.length;
  }
}

/// Troca o conteúdo do arquivo SAF [dest] pelo de [src] (caminho comum). Grava ao lado e só depois apaga o antigo
/// e renomeia: se falhar no meio, sempre sobra uma versão inteira (a antiga ou a nova com nome ".x.nexa-tmp").
Future<int> safReplaceFile(String src, String dest) async {
  final parent = await safDoc(parentOf(dest)), old = await safDoc(dest);
  if (parent == null || old == null) throw FileSystemException('SAF', dest);
  final staging = await uniquePath(parentOf(dest), '.${baseName(dest)}.nexa-tmp');
  final n = await safCopyIn(parent, src, baseName(staging));
  await safDelete(old, dest);
  await safRename((parent.$1, safDocId(staging)!), staging, baseName(dest));
  return n;
}

/// Cópia temporária de um arquivo SAF para abrir nos visualizadores e apps (que precisam de um caminho comum).
/// Cada cópia fica numa pasta própria, com o nome original (o editor mostra o nome e escolhe a linguagem por ele).
/// As de mais de um dia são apagadas aqui: um app externo pode ainda estar lendo as recentes.
Future<String?> safTempCopy(String path) async {
  final doc = await safDoc(path);
  if (doc == null) return null;
  final root = await Directory(joinPath((await appTempDir()).path, 'saf')).create(recursive: true);
  await _dropStale(root);
  final dir = await root.createTemp();
  final dest = joinPath(dir.path, baseName(path));
  try {
    await safCopyOut(doc, path, dest);
  } catch (_) {
    await dir.delete(recursive: true).catchError((_) => dir);
    rethrow;
  }
  return dest;
}

Future<void> _dropStale(Directory root) async {
  final old = DateTime.now().subtract(const Duration(days: 1));
  try {
    await for (final e in root.list(followLinks: false)) {
      if ((await e.stat()).modified.isBefore(old)) await e.delete(recursive: true);
    }
  } on FileSystemException {
    // Limpeza é só arrumação: na próxima abertura tenta de novo.
  }
}
