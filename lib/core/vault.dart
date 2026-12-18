import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;
import 'package:pointycastle/export.dart';

import 'fs.dart';
import 'jobs.dart';
import '../l10n/l10n.dart';

// Cofre: chave mestra aleatória (256 bits) guardada em vault.json, cifrada com uma chave
// derivada da senha (PBKDF2-SHA256). Cada arquivo vira "<aleatório>.nxv":
//   "NXV1" | prefixo do IV (8 bytes) | blocos [tamanho u32 | AES-256-CTR | HMAC-SHA256]
// O bloco 0 guarda nome/caminho original; os demais, o conteúdo em fatias de 1 MiB.
// O HMAC (encrypt-then-MAC) cobre prefixo + número do bloco (impede reordenar) + marca de
// último bloco (impede truncar). CTR+HMAC em vez de GCM: o GHASH do pointycastle em Dart
// puro roda a ~1 MB/s; assim fica ~15x mais rápido. Sem a senha não há recuperação.

const _magic = [0x4E, 0x58, 0x56, 0x31]; // "NXV1"
const _chunk = 1 << 20;
const _iterations = 600000; // recomendação OWASP (2023+) para PBKDF2-HMAC-SHA256
const _keyFile = 'vault.json';

class VaultException implements Exception {
  const VaultException(this.message);
  final String message;
  @override
  String toString() => message;
}

class VaultItem {
  const VaultItem({
    required this.path,
    required this.name,
    required this.origin,
    required this.size,
    required this.modified,
  });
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

const _tagLen = 32;
VaultException get _corrupt => VaultException(currentL10n.coreVaultCorrupt);

Uint8List _hmac(List<int> key, List<int> data) => Uint8List.fromList(hash.Hmac(hash.sha256, key).convert(data).bytes);

/// Cifra [data] como bloco [counter] e anexa o HMAC. Chaves de cifra e MAC derivadas de [key].
Uint8List _seal(Uint8List key, Uint8List prefix, int counter, int last, Uint8List data) {
  final iv = Uint8List(16)
    ..setAll(0, prefix)
    ..buffer.asByteData().setUint32(8, counter);
  final ct = (SICStreamCipher(
    AESEngine(),
  )..init(true, ParametersWithIV(KeyParameter(_hmac(key, utf8.encode('enc'))), iv))).process(data);
  return Uint8List(ct.length + _tagLen)
    ..setAll(0, ct)
    ..setAll(ct.length, _tag(key, iv, last, ct));
}

Uint8List _unseal(Uint8List key, Uint8List prefix, int counter, int last, Uint8List block) {
  if (block.length < _tagLen) throw _corrupt;
  final iv = Uint8List(16)
    ..setAll(0, prefix)
    ..buffer.asByteData().setUint32(8, counter);
  final ct = Uint8List.sublistView(block, 0, block.length - _tagLen);
  final expected = _tag(key, iv, last, ct);
  var diff = 0; // comparação em tempo constante
  for (var i = 0; i < _tagLen; i++) {
    diff |= expected[i] ^ block[ct.length + i];
  }
  if (diff != 0) throw _corrupt;
  return (SICStreamCipher(
    AESEngine(),
  )..init(false, ParametersWithIV(KeyParameter(_hmac(key, utf8.encode('enc'))), iv))).process(ct);
}

Uint8List _tag(Uint8List key, Uint8List iv, int last, Uint8List ct) {
  final msg = Uint8List(17 + ct.length)
    ..setAll(0, iv)
    ..[16] = last
    ..setAll(17, ct);
  return _hmac(_hmac(key, utf8.encode('mac')), msg);
}

Uint8List _derive(String password, Uint8List salt, int iterations) => (PBKDF2KeyDerivator(
  HMac(SHA256Digest(), 64),
)..init(Pbkdf2Parameters(salt, iterations, 32))).process(Uint8List.fromList(utf8.encode(password)));

bool vaultExists(String dir) => File(joinPath(dir, _keyFile)).existsSync();

/// Cria o cofre e devolve a chave mestra. Lento de propósito (PBKDF2): rode num isolate.
Uint8List createVault(String dir, String password) {
  if (vaultExists(dir)) throw VaultException(currentL10n.coreVaultExists);
  Directory(dir).createSync(recursive: true);
  File(joinPath(dir, '.nomedia')).writeAsStringSync(''); // galerias ignoram a pasta
  final master = _random(32);
  _writeKeyFile(dir, password, master);
  return master;
}

/// Embrulha a chave mestra com a senha e grava vault.json de forma atômica.
void _writeKeyFile(String dir, String password, Uint8List master) {
  final salt = _random(16), nonce = _random(8);
  final wrapped = _seal(_derive(password, salt, _iterations), nonce, 0, 1, master);
  final json = {
    'v': 1,
    'iter': _iterations,
    'salt': salt,
    'nonce': nonce,
    'key': wrapped,
  }.map((k, v) => MapEntry(k, v is Uint8List ? base64.encode(v) : v));
  final keyTmp = joinPath(dir, '$_keyFile.tmp'); // atômico: queda no meio não deixa cofre quebrado
  File(keyTmp).writeAsStringSync(jsonEncode(json), flush: true);
  File(keyTmp).renameSync(joinPath(dir, _keyFile));
}

/// Troca a senha sem recifrar os arquivos: só a chave mestra muda de embrulho.
void changeVaultPassword(String dir, String old, String password) =>
    _writeKeyFile(dir, password, unlockVault(dir, old));

/// Senha que cai nas primeiras tentativas de quem copiar o vault.json e testar à vontade.
bool isWeakVaultPassword(String p) {
  if (p.length < 8 || p.split('').toSet().length < 5) return true;
  if (p.length < 12 && RegExp(r'^\d+$').hasMatch(p)) return true;
  // Sequências ("12345", "abcde") e palavras óbvias não contam para o tamanho.
  final low = p.toLowerCase();
  var run = 0;
  for (var i = 1; i < low.length; i++) {
    if ((low.codeUnitAt(i) - low.codeUnitAt(i - 1)).abs() == 1) run++;
  }
  final rest = low.replaceAll(RegExp('senha|password|qwerty|asdf|admin|nexa|cofre|vault'), '');
  return run > low.length ~/ 2 || rest.length < 5;
}

/// Devolve a chave mestra ou lança [VaultException] com senha errada.
Uint8List unlockVault(String dir, String password) {
  final int iter;
  final Uint8List salt, nonce, wrapped;
  try {
    final j = jsonDecode(File(joinPath(dir, _keyFile)).readAsStringSync()) as Map<String, dynamic>;
    Uint8List b(String k) => base64.decode(j[k] as String);
    (iter, salt, nonce, wrapped) = (j['iter'] as int, b('salt'), b('nonce'), b('key'));
  } on Object {
    // Inclui campo faltando ou base64 inválido: antes vazavam TypeError/FormatException em vez da mensagem.
    throw VaultException(currentL10n.coreVaultKeyDamaged);
  }
  // Limite: um vault.json adulterado com iterações absurdas travaria o desbloqueio. O nonce tem 8 bytes (o
  // contador ocupa o resto do IV); outro tamanho dava RangeError.
  if (iter < 1 || iter > 10000000 || nonce.length != 8) throw VaultException(currentL10n.coreVaultKeyDamaged);
  final Uint8List master;
  try {
    master = _unseal(_derive(password, salt, iter), nonce, 0, 1, wrapped);
  } on VaultException {
    throw VaultException(currentL10n.coreVaultWrongPassword);
  }
  // Cofre criado com menos iterações: reforça a proteção da chave agora que a senha foi conferida.
  if (iter < _iterations) {
    try {
      _writeKeyFile(dir, password, master);
    } on FileSystemException {
      // sem escrita agora: tenta de novo no próximo desbloqueio
    }
  }
  return master;
}

void _writeBlock(RandomAccessFile out, Uint8List data) {
  out.writeFromSync((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List());
  out.writeFromSync(data);
}

Uint8List? _readBlock(RandomAccessFile f) {
  final head = f.readSync(4);
  if (head.isEmpty) return null;
  if (head.length < 4) throw _corrupt;
  final len = ByteData.sublistView(head).getUint32(0);
  if (len > _chunk + 64 * 1024) throw _corrupt;
  final data = f.readSync(len);
  if (data.length != len) throw _corrupt;
  return data;
}

/// Cifra [src] para dentro de [vaultDir]. Não apaga o original (quem chama decide).
/// [origin]: nome e lugar a lembrar, se não forem os de [src].
String encryptIntoVault(Uint8List key, String src, String vaultDir, {String? origin}) {
  final st = File(src).statSync();
  final name = '${_random(12).map((b) => b.toRadixString(16).padLeft(2, '0')).join()}.nxv';
  final target = joinPath(vaultDir, name), tmp = '$target.part';
  final prefix = _random(8);
  final meta = utf8.encode(
    jsonEncode({
      'name': baseName(origin ?? src),
      'origin': origin ?? src,
      'size': st.size,
      'mtime': st.modified.millisecondsSinceEpoch,
    }),
  );
  final input = File(src).openSync();
  final out = File(tmp).openSync(mode: FileMode.write);
  try {
    out.writeFromSync([..._magic, ...prefix]);
    _writeBlock(out, _seal(key, prefix, 0, 0, Uint8List.fromList(meta)));
    var counter = 1;
    while (true) {
      final data = input.readSync(_chunk);
      final last = input.positionSync() >= st.size || data.length < _chunk ? 1 : 0;
      _writeBlock(out, _seal(key, prefix, counter++, last, data));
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
      throw VaultException(currentL10n.coreVaultNotVaultFile);
    }
    final prefix = Uint8List.fromList(head.sublist(4));
    final block = _readBlock(f) ?? (throw _corrupt);
    final meta = jsonDecode(utf8.decode(_unseal(key, prefix, 0, 0, block))) as Map<String, dynamic>;
    return (f, prefix, meta);
  } on Object {
    f.closeSync();
    rethrow;
  }
}

bool _listEq(List<int> a, List<int> b) =>
    a.length == b.length && Iterable.generate(a.length).every((i) => a[i] == b[i]);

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

/// Decifra e autentica todos os blocos de conteúdo de [path], entregando cada um a [sink].
void _readContent(Uint8List key, String path, void Function(Uint8List) sink) {
  final (f, prefix, _) = _open(key, path);
  try {
    final length = f.lengthSync();
    for (var counter = 1; ; counter++) {
      final block = _readBlock(f) ?? (throw VaultException(currentL10n.coreVaultIncomplete));
      final last = f.positionSync() >= length ? 1 : 0; // truncado => o bloco final não foi cifrado com 1
      sink(_unseal(key, prefix, counter, last, block));
      if (last == 1) break;
    }
  } finally {
    f.closeSync();
  }
}

/// Decifra [path] para [outPath] (via temporário: nunca deixa arquivo pela metade).
void decryptFromVault(Uint8List key, String path, String outPath) {
  final tmp = '$outPath.nexa-tmp';
  RandomAccessFile? out;
  try {
    out = File(tmp).openSync(mode: FileMode.write);
    _readContent(key, path, out.writeFromSync);
    out
      ..flushSync()
      ..closeSync();
    out = null;
    File(tmp).renameSync(outPath);
  } on Object {
    try {
      out?.closeSync();
    } on FileSystemException {
      // já fechado
    }
    if (File(tmp).existsSync()) File(tmp).deleteSync();
    rethrow;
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

/// Cifra e confere o conteúdo inteiro (MAC de todos os blocos): depois disso dá para apagar o original.
void _encryptChecked(Uint8List key, String src, String vaultDir, {String? origin}) {
  final enc = encryptIntoVault(key, src, vaultDir, origin: origin);
  var size = 0;
  try {
    _readContent(key, enc, (b) => size += b.length);
  } on VaultException {
    size = -1;
  }
  if (size != File(src).lengthSync()) {
    File(enc).deleteSync();
    throw VaultException(currentL10n.coreVaultVerifyFailed(baseName(src)));
  }
}

/// Devolve ao cofre o que foi editado em [openedDir], onde [item] foi decifrado como [name] (com [modified] e [size]
/// naquele momento). Arquivos novos ao lado, como a foto editada salva em cópia, entram também.
void absorbIntoVault(
  Uint8List key,
  String vaultDir,
  String item,
  String openedDir,
  String name,
  DateTime modified,
  int size,
) {
  // Só lê o item se houver o que guardar: ele pode já ter sido apagado ou restaurado.
  late final origin = readVaultItem(key, item).origin;
  File? edited;
  for (final f in Directory(openedDir).listSync(recursive: true, followLinks: false).whereType<File>()) {
    final relative = f.path.substring(openedDir.length + 1);
    if (relative.endsWith('.nexa-tmp')) continue;
    if (relative == name) {
      final now = f.statSync();
      if (now.size != size || now.modified != modified) edited = f;
      continue;
    }
    _encryptChecked(key, f.path, vaultDir, origin: joinPath(parentOf(origin), relative.replaceAll(r'\', '/')));
    f.deleteSync(); // guardado: se algo falhar adiante, tentar de novo não duplica
  }
  // Por último, porque o item antigo é quem diz de onde os outros vieram.
  if (edited == null) return;
  _encryptChecked(key, edited.path, vaultDir, origin: origin);
  edited.deleteSync();
  File(item).deleteSync(); // só agora: a versão nova já está guardada e conferida
}

/// Move arquivos (e o conteúdo de pastas) para o cofre: cifra, confere e só então apaga o original.
/// Retorna os caminhos originais removidos (para atualizar a galeria).
List<String> hideInVault(Uint8List key, List<String> paths, String vaultDir, Report report) {
  final removed = <String>[];
  for (final p in paths) {
    if (isWithin(vaultDir, p)) throw VaultException(currentL10n.coreVaultOwnItems);
    final files = FileSystemEntity.isDirectorySync(p)
        ? Directory(p).listSync(recursive: true, followLinks: false).whereType<File>().map((f) => f.path).toList()
        : [p];
    // Pasta que contém o cofre (ex.: a raiz): nunca cifra vault.json/.nxv dentro dele mesmo.
    for (final f in files.where((f) => !isWithin(vaultDir, f))) {
      _encryptChecked(key, f, vaultDir);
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
      target = joinPath(
        dir,
        dot > 0 ? '${item.name.substring(0, dot)} ($i)${item.name.substring(dot)}' : '${item.name} ($i)',
      );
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

/// Impressão do vault.json: muda se o cofre for apagado e recriado. Usada para não aceitar uma chave
/// guardada (digital) de um cofre antigo — arquivos novos ficariam com uma chave que a senha não abre.
String vaultIdentity(String dir) => hash.sha256.convert(File(joinPath(dir, _keyFile)).readAsBytesSync()).toString();
