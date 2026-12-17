import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pinenacl/tweetnacl.dart' show TweetNaCl;
import 'package:pinenacl/x25519.dart' show EncryptedMessage, SecretBox;

import 'spake2.dart' show hkdfBytes;

// Canal cifrado do Remetente. X25519 efêmero a cada envio + XSalsa20-Poly1305 (o mesmo SecretBox do Wormhole).
//
// Ordem: quem envia manda só o hash da sua chave (/hello), recebe a chave de quem recebe e só então revela a sua
// (/key). Assim ninguém no meio consegue escolher chaves depois de ver as do outro lado para forçar o mesmo
// código de confirmação: cada tentativa acerta o código de 6 dígitos com chance de 1 em 1 milhão, e quem recebe
// guarda só uma troca pendente por endereço. As duas pessoas conferem o código antes de qualquer arquivo sair:
// quem envia antes de mandar a oferta (/offer), quem recebe antes de aceitá-la. Cada código errado e cancelado
// queima a tentativa.

const nearbyProtocol = 2;

/// Par de chaves X25519 de um único envio.
class NearbyKeys {
  NearbyKeys._(this._secret, this.public);

  factory NearbyKeys.generate() {
    final r = Random.secure();
    final secret = Uint8List.fromList(List.generate(32, (_) => r.nextInt(256)));
    return NearbyKeys._(secret, TweetNaCl.crypto_scalarmult_base(Uint8List(32), secret));
  }

  final Uint8List _secret;
  final Uint8List public;

  /// Compromisso com a chave pública, revelada só depois.
  List<int> get commitment => nearbyCommitment(public);

  /// Segredo comum com [theirs]; lança se a chave do outro lado for de ordem baixa (segredo previsível).
  Uint8List agree(List<int> theirs) {
    if (theirs.length != 32) throw const FormatException('chave inválida');
    final shared = TweetNaCl.crypto_scalarmult(Uint8List(32), _secret, Uint8List.fromList(theirs));
    if (shared.every((b) => b == 0)) throw const FormatException('chave inválida');
    return shared;
  }
}

List<int> nearbyCommitment(List<int> public) => sha256.convert([...utf8.encode('nexa-nearby-commit'), ...public]).bytes;

/// Chave da sessão e código de confirmação, iguais nos dois lados. [sender]/[receiver]: chaves públicas.
({SecretBox box, String code}) nearbySession(Uint8List shared, List<int> sender, List<int> receiver) {
  final context = [...utf8.encode('nexa-nearby-v$nearbyProtocol'), ...sender, ...receiver];
  final key = hkdfBytes(shared, [...context, 0]);
  final codeBytes = hkdfBytes(shared, [...context, 1], 4);
  final n = codeBytes.buffer.asByteData().getUint32(0) % 1000000;
  final digits = n.toString().padLeft(6, '0');
  return (box: SecretBox(key), code: '${digits.substring(0, 3)} ${digits.substring(3)}');
}

/// Domínio 0 = mensagens de controle (oferta, fim); arquivo i usa o domínio i + 1. Nonce = domínio + contador:
/// nunca se repete na sessão, e repetir, pular ou trocar blocos de ordem/arquivo é percebido.
Uint8List _nonce(int domain, int counter) => Uint8List(24)
  ..buffer.asByteData().setUint32(8, domain)
  ..buffer.asByteData().setUint64(16, counter);

const _maxRecord = 1 << 20;

/// Bloco cifrado: tamanho u32 | nonce | texto cifrado.
Uint8List sealRecord(SecretBox box, int domain, int counter, List<int> data) {
  if (data.length > _maxRecord) throw ArgumentError('bloco grande demais');
  final sealed = box.encrypt(Uint8List.fromList(data), nonce: _nonce(domain, counter));
  return Uint8List(4 + sealed.length)
    ..buffer.asByteData().setUint32(0, sealed.length)
    ..setAll(4, sealed);
}

Uint8List _open(SecretBox box, Uint8List sealed, int domain, int counter) {
  final want = _nonce(domain, counter);
  for (var i = 0; i < 24; i++) {
    if (sealed[i] != want[i]) throw const FormatException('bloco fora de ordem');
  }
  try {
    return box.decrypt(EncryptedMessage.fromList(sealed));
  } on Object {
    throw const FormatException('bloco adulterado'); // pinenacl lança Exception genérica
  }
}

/// Um único bloco (oferta, fim) já lido por inteiro.
Uint8List openRecord(SecretBox box, int domain, int counter, List<int> bytes) {
  if (bytes.length < 4) throw const FormatException('bloco inválido');
  final b = Uint8List.fromList(bytes);
  final size = b.buffer.asByteData().getUint32(0);
  if (size != b.length - 4 || size < 40) throw const FormatException('bloco inválido');
  return _open(box, Uint8List.sublistView(b, 4), domain, counter);
}

/// Decifra o corpo de um arquivo, bloco a bloco, sem juntar tudo na memória.
Stream<List<int>> openRecords(Stream<List<int>> input, SecretBox box, int domain) async* {
  var counter = 0;
  var pending = Uint8List(0);
  await for (final chunk in input) {
    pending = pending.isEmpty
        ? Uint8List.fromList(chunk)
        : (BytesBuilder(copy: false)
                ..add(pending)
                ..add(chunk))
              .takeBytes();
    var pos = 0;
    while (pending.length - pos >= 4) {
      final size = ByteData.sublistView(pending, pos, pos + 4).getUint32(0);
      if (size < 40 || size > _maxRecord + 40) throw const FormatException('bloco inválido');
      if (pending.length - pos - 4 < size) break;
      yield _open(box, Uint8List.sublistView(pending, pos + 4, pos + 4 + size), domain, counter++);
      pos += 4 + size;
    }
    pending = Uint8List.sublistView(pending, pos);
  }
  if (pending.isNotEmpty) throw const FormatException('bloco incompleto');
}
