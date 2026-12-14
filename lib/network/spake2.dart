import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

// SPAKE2 simétrico em Ed25519, igual ao do Magic Wormhole: os dois lados digitam o mesmo código curto e chegam à
// mesma chave forte. Quem escuta não consegue testar códigos depois; cada tentativa exige uma conexão nova.
// BigInt não tem tempo constante: aceitável porque os segredos valem para uma única conversa.

final _q = BigInt.two.pow(255) - BigInt.from(19);
final _order = BigInt.two.pow(252) + BigInt.parse('27742317777372353535851937790883648493');
final _d = -BigInt.from(121665) * BigInt.from(121666).modInverse(_q) % _q;
final _sqrtMinus1 = BigInt.two.modPow((_q - BigInt.one) ~/ BigInt.from(4), _q);

/// HKDF-SHA256 sem sal.
Uint8List hkdf(List<int> key, String info, [int length = 32]) => hkdfBytes(key, utf8.encode(info), length);

Uint8List hkdfBytes(List<int> key, List<int> info, [int length = 32]) {
  final mac = Hmac(sha256, Hmac(sha256, Uint8List(32)).convert(key).bytes);
  final out = BytesBuilder();
  var block = const <int>[];
  for (var i = 1; out.length < length; i++) {
    block = mac.convert([...block, ...info, i]).bytes;
    out.add(block);
  }
  return Uint8List.sublistView(out.takeBytes(), 0, length);
}

BigInt _bigEndian(List<int> b) => b.fold(BigInt.zero, (n, x) => (n << 8) | BigInt.from(x));

/// Ponto em coordenadas estendidas (X, Y, Z, T).
class _Point {
  const _Point(this.x, this.y, this.z, this.t);
  factory _Point.affine(BigInt x, BigInt y) => _Point(x, y, BigInt.one, x * y % _q);
  final BigInt x, y, z, t;

  static final zero = _Point.affine(BigInt.zero, BigInt.one);
  static final base = () {
    final y = BigInt.from(4) * BigInt.from(5).modInverse(_q) % _q;
    return _Point.affine(_recoverX(y), y);
  }();

  /// Ponto que ninguém sabe escrever como múltiplo da base.
  static final blinding = () {
    final seed = hkdf(utf8.encode('symmetric'), 'SPAKE2 arbitrary element', 48);
    for (var y = _bigEndian(seed) % _q; ; y = (y + BigInt.one) % _q) {
      final p = _Point.affine(_recoverX(y), y);
      if (!p._onCurve) continue;
      final p8 = p * BigInt.from(8);
      if (!p8._isZero) return p8;
    }
  }();

  static BigInt _recoverX(BigInt y) {
    final xx = (y * y - BigInt.one) * (_d * y * y + BigInt.one).modInverse(_q) % _q;
    var x = xx.modPow((_q + BigInt.from(3)) ~/ BigInt.from(8), _q);
    if ((x * x - xx) % _q != BigInt.zero) x = x * _sqrtMinus1 % _q;
    return x.isOdd ? _q - x : x;
  }

  /// Só para pontos com z = 1.
  bool get _onCurve => (-x * x + y * y - BigInt.one - _d * x * x * y * y) % _q == BigInt.zero;
  bool get _isZero => x % _q == BigInt.zero && (y - z) % _q == BigInt.zero;

  _Point operator +(_Point o) {
    final a = (y - x) * (o.y - o.x) % _q, b = (y + x) * (o.y + o.x) % _q;
    final c = BigInt.two * _d * t * o.t % _q, d = BigInt.two * z * o.z % _q;
    final e = b - a, f = d - c, g = d + c, h = b + a;
    return _Point(e * f % _q, g * h % _q, f * g % _q, e * h % _q);
  }

  _Point operator *(BigInt n) {
    var result = zero, p = this;
    for (var k = n; k > BigInt.zero; k >>= 1) {
      if (k.isOdd) result += p;
      p += p;
    }
    return result;
  }

  Uint8List encode() {
    final inv = z.modInverse(_q), ax = x * inv % _q;
    var n = y * inv % _q;
    if (ax.isOdd) n |= BigInt.one << 255;
    return Uint8List.fromList([for (var i = 0; i < 32; i++) ((n >> (8 * i)) & BigInt.from(255)).toInt()]);
  }

  /// Recusa o que não for ponto válido do grupo certo: aceitar vazaria a chave.
  static _Point decode(List<int> bytes) {
    if (bytes.length != 32) throw const FormatException('ponto inválido');
    final n = _bigEndian(bytes.reversed.toList());
    final y = n & ((BigInt.one << 255) - BigInt.one);
    var x = _recoverX(y);
    if (x.isOdd != (n >> 255).isOdd) x = _q - x;
    final p = _Point.affine(x, y);
    if (!p._onCurve || p._isZero || !(p * _order)._isZero) throw const FormatException('ponto inválido');
    return p;
  }
}

class Spake2 {
  Spake2(String code, String appId, {BigInt? secret})
    : _password = utf8.encode(code),
      _id = utf8.encode(appId),
      _secret = secret ?? _randomScalar();

  final List<int> _password, _id;
  final BigInt _secret;

  static BigInt _randomScalar() {
    final r = Random.secure();
    return _bigEndian(List.generate(64, (_) => r.nextInt(256))) % _order;
  }

  late final BigInt _pw = _bigEndian(hkdf(_password, 'SPAKE2 pw', 48)) % _order;
  late final Uint8List _mine = (_Point.base * _secret + _Point.blinding * _pw).encode();

  Uint8List get message => Uint8List.fromList([0x53, ..._mine]); // "S": lado simétrico

  /// Chave comum, a partir da mensagem do outro lado. Código diferente dá chave diferente, sem erro aqui.
  Uint8List finish(List<int> inbound) {
    if (inbound.length != 33 || inbound.first != 0x53) throw const FormatException('mensagem inválida');
    final theirs = inbound.sublist(1);
    var order = 0;
    for (var i = 0; i < 32 && order == 0; i++) {
      order = _mine[i] - theirs[i];
    }
    if (order == 0) throw const FormatException('mensagem refletida');
    final shared = (_Point.decode(theirs) + _Point.blinding * (_order - _pw)) * _secret;
    return Uint8List.fromList(
      sha256.convert([
        ...sha256.convert(_password).bytes,
        ...sha256.convert(_id).bytes,
        if (order < 0) ...[..._mine, ...theirs] else ...[...theirs, ..._mine],
        ...shared.encode(),
      ]).bytes,
    );
  }
}
