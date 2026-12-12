import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import 'fs.dart';
import 'jobs.dart';

// Cofre: chave mestra aleatória (256 bits) guardada em vault.json, cifrada com uma chave
// derivada da senha (PBKDF2-SHA256). Cada arquivo vira "<aleatório>.nxv":
//   "NXV1" | prefixo do nonce (8 bytes) | blocos [tamanho u32 | AES-256-GCM]
// O bloco 0 guarda nome/caminho original; os demais, o conteúdo em fatias de 1 MiB.
// Nonce = prefixo + número do bloco (impede reordenar); o último bloco leva AAD=1
// (impede truncar). Sem a senha não há recuperação — de propósito.

const _magic = [0x4E, 0x58, 0x56, 0x31]; // "NXV1"
const _chunk = 1 << 20;
const _iterations = 210000; // recomendação OWASP para PBKDF2-HMAC-SHA256
const _keyFile = 'vault.json';

class VaultException implements Exception {
  const VaultException(this.message);
  final String message;
  @override
  String toString() => message;
}

class VaultItem {
  const VaultItem({required this.path, required this.name, required this.origin, required this.size, required this.modified});
  final String path; // arquivo .nxv
  final String name;
  final String origin; // caminho original, para restaurar no mesmo lugar
  final int size;
  final DateTime modified;
}

Uint8List _random(int n) {
  final r = Random.secure();
  return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
}

Uint8List _gcm(bool encrypt, Uint8List key, Uint8List nonce, Uint8List data, int last) {
  final c = GCMBlockCipher(AESEngine())
    ..init(encrypt, AEADParameters(KeyParameter(key), 128, nonce, Uint8List.fromList([last])));
  try {
    return c.process(data);
  } on InvalidCipherTextException {
    throw const VaultException('Arquivo do cofre corrompido ou alterado');
  }
}

Uint8List _derive(String password, Uint8List salt, int iterations) =>
    (PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))..init(Pbkdf2Parameters(salt, iterations, 32)))
        .process(Uint8List.fromList(utf8.encode(password)));

bool vaultExists(String dir) => File(joinPath(dir, _keyFile)).existsSync();

/// Cria o cofre e devolve a chave mestra. Lento de propósito (PBKDF2): rode num isolate.
Uint8List createVault(String dir, String password) {
  if (vaultExists(dir)) throw const VaultException('O cofre já existe');
  Directory(dir).createSync(recursive: true);
  File(joinPath(dir, '.nomedia')).writeAsStringSync(''); // galerias ignoram a pasta
  final master = _random(32), salt = _random(16), nonce = _random(12);
  final wrapped = _gcm(true, _derive(password, salt, _iterations), nonce, master, 0);
  final json = {'v': 1, 'iter': _iterations, 'salt': salt, 'nonce': nonce, 'key': wrapped}
      .map((k, v) => MapEntry(k, v is Uint8List ? base64.encode(v) : v));
  File(joinPath(dir, _keyFile)).writeAsStringSync(jsonEncode(json), flush: true);
  return master;
}

/// Devolve a chave mestra ou lança [VaultException] com senha errada.
Uint8List unlockVault(String dir, String password) {
  final j = jsonDecode(File(joinPath(dir, _keyFile)).readAsStringSync()) as Map<String, dynamic>;
  Uint8List b(String k) => base64.decode(j[k] as String);
  try {
    return _gcm(false, _derive(password, b('salt'), j['iter'] as int), b('nonce'), b('key'), 0);
  } on VaultException {
    throw const VaultException('Senha incorreta');
  }
}

Uint8List _nonce(Uint8List prefix, int counter) =>
    Uint8List(12)
      ..setAll(0, prefix)
      ..buffer.asByteData().setUint32(8, counter);

void _writeBlock(RandomAccessFile out, Uint8List data) {
  out.writeFromSync((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List());
  out.writeFromSync(data);
}

Uint8List? _readBlock(RandomAccessFile f) {
  final head = f.readSync(4);
  if (head.isEmpty) return null;
  if (head.length < 4) throw const VaultException('Arquivo do cofre corrompido ou alterado');
  final len = ByteData.sublistView(head).getUint32(0);
  if (len > _chunk + 64 * 1024) throw const VaultException('Arquivo do cofre corrompido ou alterado');
  final data = f.readSync(len);
  if (data.length != len) throw const VaultException('Arquivo do cofre corrompido ou alterado');
  return data;
}

/// Cifra [src] para dentro de [vaultDir]. Não apaga o original (quem chama decide).
String encryptIntoVault(Uint8List key, String src, String vaultDir) {
  final st = File(src).statSync();
  final name = '${_random(12).map((b) => b.toRadixString(16).padLeft(2, '0')).join()}.nxv';
  final target = joinPath(vaultDir, name), tmp = '$target.part';
  final prefix = _random(8);
  final meta = utf8.encode(jsonEncode({'name': baseName(src), 'origin': src, 'size': st.size, 'mtime': st.modified.millisecondsSinceEpoch}));
  final input = File(src).openSync();
  final out = File(tmp).openSync(mode: FileMode.write);
  try {
    out.writeFromSync([..._magic, ...prefix]);
    _writeBlock(out, _gcm(true, key, _nonce(prefix, 0), Uint8List.fromList(meta), 0));
    var counter = 1;
    while (true) {
      final data = input.readSync(_chunk);
      final last = input.positionSync() >= st.size || data.length < _chunk ? 1 : 0;
      _writeBlock(out, _gcm(true, key, _nonce(prefix, counter++), data, last));
      if (last == 1) break;
    }
    out
      ..flushSync()
      ..closeSync();
    File(tmp).renameSync(target);
    return target;
  } on Object {
    try {
      out.closeSync();
    } on FileSystemException {
      // já fechado
    }
    if (File(tmp).existsSync()) File(tmp).deleteSync();
    rethrow;
  } finally {
    input.closeSync();
  }
}

(RandomAccessFile, Uint8List, Map<String, dynamic>) _open(Uint8List key, String path) {
  final f = File(path).openSync();
  try {
    final head = f.readSync(12);
    if (head.length != 12 || !_listEq(head.sublist(0, 4), _magic)) {
      throw const VaultException('Não é um arquivo do cofre');
    }
    final prefix = Uint8List.fromList(head.sublist(4));
    final block = _readBlock(f) ?? (throw const VaultException('Arquivo do cofre corrompido ou alterado'));
    final meta = jsonDecode(utf8.decode(_gcm(false, key, _nonce(prefix, 0), block, 0))) as Map<String, dynamic>;
    return (f, prefix, meta);
  } on Object {
    f.closeSync();
    rethrow;
  }
}

bool _listEq(List<int> a, List<int> b) => a.length == b.length && Iterable.generate(a.length).every((i) => a[i] == b[i]);

VaultItem readVaultItem(Uint8List key, String path) {
  final (f, _, m) = _open(key, path);
  f.closeSync();
  return VaultItem(
    path: path,
    name: m['name'] as String,
    origin: m['origin'] as String,
    size: m['size'] as int,
    modified: DateTime.fromMillisecondsSinceEpoch(m['mtime'] as int),
  );
}

/// Decifra [path] para [outPath] (via temporário: nunca deixa arquivo pela metade).
void decryptFromVault(Uint8List key, String path, String outPath) {
  final (f, prefix, _) = _open(key, path);
  final tmp = '$outPath.nexa-tmp';
  final out = File(tmp).openSync(mode: FileMode.write);
  try {
    final length = f.lengthSync();
    for (var counter = 1; ; counter++) {
      final block = _readBlock(f) ?? (throw const VaultException('Arquivo do cofre incompleto'));
      final last = f.positionSync() >= length ? 1 : 0; // truncado => o bloco final não foi cifrado com 1
      out.writeFromSync(_gcm(false, key, _nonce(prefix, counter), block, last));
      if (last == 1) break;
    }
    out
      ..flushSync()
      ..closeSync();
    File(tmp).renameSync(outPath);
  } on Object {
    try {
      out.closeSync();
    } on FileSystemException {
      // já fechado
    }
    if (File(tmp).existsSync()) File(tmp).deleteSync();
    rethrow;
  } finally {
    f.closeSync();
  }
}

List<VaultItem> listVault(Uint8List key, String vaultDir) {
  final dir = Directory(vaultDir);
  if (!dir.existsSync()) return const [];
  final items = <VaultItem>[];
  for (final e in dir.listSync()) {
    if (e is! File || !e.path.endsWith('.nxv')) continue;
    try {
      items.add(readVaultItem(key, e.path));
    } on Object {
      // Arquivo estranho/corrompido: não derruba a lista inteira.
    }
  }
  return items..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

/// Move arquivos (e o conteúdo de pastas) para o cofre: cifra, confere e só então apaga o original.
/// Retorna os caminhos originais removidos (para atualizar a galeria).
List<String> hideInVault(Uint8List key, List<String> paths, String vaultDir, Report report) {
  final removed = <String>[];
  for (final p in paths) {
    final files = FileSystemEntity.isDirectorySync(p)
        ? Directory(p).listSync(recursive: true, followLinks: false).whereType<File>().map((f) => f.path).toList()
        : [p];
    for (final f in files) {
      final enc = encryptIntoVault(key, f, vaultDir);
      if (readVaultItem(key, enc).size != File(f).lengthSync()) {
        File(enc).deleteSync();
        throw VaultException('Falha ao conferir "${baseName(f)}"');
      }
      File(f).deleteSync();
      removed.add(f);
      report(removed.length);
    }
    final d = Directory(p);
    if (d.existsSync() && d.listSync(recursive: true).whereType<File>().isEmpty) d.deleteSync(recursive: true);
  }
  return removed;
}

/// Restaura para o local original (ou [destDir]) sem sobrescrever nada. Retorna os novos caminhos.
List<String> restoreFromVault(Uint8List key, List<String> vaultFiles, String? destDir, Report report) {
  final out = <String>[];
  for (final v in vaultFiles) {
    final item = readVaultItem(key, v);
    final dir = destDir ?? parentOf(item.origin);
    Directory(dir).createSync(recursive: true);
    var target = joinPath(dir, item.name);
    for (var i = 1; FileSystemEntity.typeSync(target) != FileSystemEntityType.notFound; i++) {
      final dot = item.name.lastIndexOf('.');
      target = joinPath(dir, dot > 0 ? '${item.name.substring(0, dot)} ($i)${item.name.substring(dot)}' : '${item.name} ($i)');
    }
    decryptFromVault(key, v, target);
    try {
      File(target).setLastModifiedSync(item.modified);
    } on FileSystemException {
      // Alguns armazenamentos do Android não deixam mudar a data: o arquivo já está salvo.
    }
    File(v).deleteSync();
    out.add(target);
    report(out.length);
  }
  return out;
}
