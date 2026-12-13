import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/vault.dart';

void main() {
  late Directory tmp;
  late String vaultDir;
  late Uint8List key;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nexa_vault_');
    vaultDir = joinPath(tmp.path, vaultFolderName);
    key = createVault(vaultDir, 'segredo 123');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Uint8List bytes(int n) => Uint8List.fromList(List.generate(n, (i) => Random(i).nextInt(256)));

  test('senha certa abre, senha errada é recusada, não recria por cima', () {
    expect(unlockVault(vaultDir, 'segredo 123'), key);
    expect(() => unlockVault(vaultDir, 'errada'), throwsA(isA<VaultException>()));
    expect(() => createVault(vaultDir, 'outra'), throwsA(isA<VaultException>()));
  });

  test('trocar a senha mantém os arquivos; a antiga deixa de abrir', () {
    final src = File(joinPath(tmp.path, 'a.txt'))..writeAsStringSync('oi');
    final enc = encryptIntoVault(key, src.path, vaultDir);
    expect(() => changeVaultPassword(vaultDir, 'errada', 'x'), throwsA(isA<VaultException>()));
    changeVaultPassword(vaultDir, 'segredo 123', 'outra frase boa');
    expect(() => unlockVault(vaultDir, 'segredo 123'), throwsA(isA<VaultException>()));
    expect(readVaultItem(unlockVault(vaultDir, 'outra frase boa'), enc).name, 'a.txt');
  });

  test('edição volta para o cofre no lugar da antiga; cópia salva ao lado entra junto', () {
    final src = File(joinPath(tmp.path, 'nota.txt'))..writeAsStringSync('antes');
    final item = encryptIntoVault(key, src.path, vaultDir);
    final opened = joinPath(tmp.path, 'aberto');
    Directory(opened).createSync();
    final copy = File(joinPath(opened, 'nota.txt'));
    decryptFromVault(key, item, copy.path);
    final st = copy.statSync();
    void absorb() => absorbIntoVault(key, vaultDir, item, opened, 'nota.txt', st.modified, st.size);

    absorb();
    expect(listVault(key, vaultDir).single.path, item, reason: 'sem edição nada muda');

    copy.writeAsStringSync('depois');
    File(joinPath(opened, 'nota 2.txt')).writeAsStringSync('nova');
    absorb();
    final items = listVault(key, vaultDir);
    expect([for (final i in items) i.name], ['nota 2.txt', 'nota.txt']);
    expect(items.last.origin, src.path);
    expect(File(item).existsSync(), isFalse);
    expect(Directory(opened).listSync(), isEmpty, reason: 'nada decifrado sobra depois de guardar');
    absorb(); // item já apagado e nada a guardar: não é erro
    decryptFromVault(key, items.last.path, copy.path);
    expect(copy.readAsStringSync(), 'depois');
  });

  test('senhas óbvias são recusadas', () {
    for (final p in ['12345678', 'abcdefgh', '11111111', 'senha123', 'Password1', '19901512', 'curta']) {
      expect(isWeakVaultPassword(p), isTrue, reason: p);
    }
    for (final p in ['gato azul 42', 'Tr0vao&mar', 'segredo 123']) {
      expect(isWeakVaultPassword(p), isFalse, reason: p);
    }
  });

  test('cifra e decifra arquivos vazios, pequenos e com vários blocos', () {
    for (final size in [0, 10, (1 << 20), (1 << 20) * 2 + 12345]) {
      final src = File(joinPath(tmp.path, 'f$size.bin'))..writeAsBytesSync(bytes(size));
      final enc = encryptIntoVault(key, src.path, vaultDir);
      expect(File(enc).readAsBytesSync().length, greaterThan(size)); // não é cópia em claro
      final item = readVaultItem(key, enc);
      expect((item.name, item.size), ('f$size.bin', size));
      final out = joinPath(tmp.path, 'out$size.bin');
      decryptFromVault(key, enc, out);
      expect(File(out).readAsBytesSync(), src.readAsBytesSync());
    }
  });

  test('detecta adulteração e truncamento, sem deixar saída pela metade', () {
    final src = File(joinPath(tmp.path, 'a.bin'))..writeAsBytesSync(bytes((1 << 20) + 500));
    final enc = encryptIntoVault(key, src.path, vaultDir);
    final good = File(enc).readAsBytesSync();
    final out = joinPath(tmp.path, 'out.bin');

    File(enc).writeAsBytesSync(Uint8List.fromList(good)..[good.length - 100] ^= 1);
    expect(() => decryptFromVault(key, enc, out), throwsA(isA<VaultException>()));

    // Remove o último bloco inteiro (4 bytes de tamanho + 500 + 32 de HMAC).
    File(enc).writeAsBytesSync(good.sublist(0, good.length - (4 + 500 + 32)));
    expect(() => decryptFromVault(key, enc, out), throwsA(isA<VaultException>()));
    expect(File(out).existsSync() || File('$out.nexa-tmp').existsSync(), isFalse);

    File(enc).writeAsBytesSync(good);
    expect(() => readVaultItem(_otherKey(), enc), throwsA(isA<VaultException>()));
  });

  test('esconder pasta e arquivo e restaurar no lugar original', () {
    final pasta = Directory(joinPath(tmp.path, 'fotos'))..createSync();
    File(joinPath(pasta.path, 'x.jpg')).writeAsStringSync('xx');
    final solto = File(joinPath(tmp.path, 'nota.txt'))..writeAsStringSync('oi');

    final removed = hideInVault(key, [pasta.path, solto.path], vaultDir, (_) {});
    expect(removed.length, 2);
    expect(pasta.existsSync() || solto.existsSync(), isFalse);

    final items = listVault(key, vaultDir);
    expect(items.map((i) => i.name), ['nota.txt', 'x.jpg']);

    solto.writeAsStringSync('novo'); // já existe algo com o nome: não sobrescreve
    restoreFromVault(key, items.map((i) => i.path).toList(), null, (_) {});
    expect(File(joinPath(pasta.path, 'x.jpg')).readAsStringSync(), 'xx');
    expect(solto.readAsStringSync(), 'novo');
    expect(File(joinPath(tmp.path, 'nota (1).txt')).readAsStringSync(), 'oi');
    expect(listVault(key, vaultDir), isEmpty);
  });

  test('esconder a pasta que contém o cofre não cifra o próprio cofre', () {
    File(joinPath(tmp.path, 'solto.txt')).writeAsStringSync('x');
    hideInVault(key, [tmp.path], vaultDir, (_) {});
    expect(unlockVault(vaultDir, 'segredo 123'), key); // vault.json intacto
    expect(listVault(key, vaultDir).map((i) => i.name), ['solto.txt']);
    expect(() => hideInVault(key, [vaultDir], vaultDir, (_) {}), throwsA(isA<VaultException>()));
  });
}

Uint8List _otherKey() => Uint8List(32);
