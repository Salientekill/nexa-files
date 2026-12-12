import 'dart:io';
import 'dart:math';

// Utilitários de rede compartilhados pelos servidores (Wi-Fi, FTP, mídia), Remetente e busca na rede.

const _readable = 'abcdefghjkmnpqrstuvwxyz23456789'; // sem 0/o, 1/l/i: fácil de ditar
const _hex = '0123456789abcdef';

/// Token aleatório seguro. [readable]: para a pessoa digitar (senha FTP, endereço do Wi-Fi).
String randomToken(int length, {bool readable = false}) {
  final chars = readable ? _readable : _hex;
  final r = Random.secure();
  return List.generate(length, (_) => chars[r.nextInt(chars.length)]).join();
}

/// Só IP literal (um nome como "10.exemplo.com" passaria no teste de prefixo e iria para a internet).
bool isPrivateIPv4(String ip) =>
    InternetAddress.tryParse(ip)?.type == InternetAddressType.IPv4 &&
    (ip.startsWith('192.168.') || ip.startsWith('10.') || RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(ip));

/// Endereços IPv4 do aparelho (sem loopback nem link-local).
Future<List<InternetAddress>> localIPv4s() async => [
  for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4))
    ...i.addresses.where((a) => !a.isLoopback && !a.isLinkLocal),
];

/// O endereço do aparelho na rede local (o privado, quando há vários).
Future<String?> localIp() async {
  final addrs = await localIPv4s();
  return (addrs.where((a) => isPrivateIPv4(a.address)).firstOrNull ?? addrs.firstOrNull)?.address;
}

/// "192.168.0.15" -> "192.168.0" (prefixo da rede /24).
String subnet24(String ip) => ip.substring(0, ip.lastIndexOf('.'));
