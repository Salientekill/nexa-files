import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../l10n/l10n.dart' show currentL10n;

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

// Placas que outro aparelho da casa não alcança: máquinas virtuais, WSL e VPNs.
final _virtual = RegExp(
  r'vethernet|wsl|hyper-v|virtualbox|vmware|vmnet|docker|veth|virbr|vpn|tun|tap|wg\d',
  caseSensitive: false,
);

/// O endereço do aparelho na rede local: entre vários, o privado de uma placa de verdade.
Future<String?> localIp() async => pickLocalIp([
  for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4))
    for (final a in i.addresses)
      if (!a.isLoopback && !a.isLinkLocal) (i.name, a.address),
]);

String? pickLocalIp(List<(String name, String ip)> found) {
  final real = found.where((f) => !_virtual.hasMatch(f.$1));
  return (real.where((f) => isPrivateIPv4(f.$2)).firstOrNull ??
          found.where((f) => isPrivateIPv4(f.$2)).firstOrNull ??
          found.firstOrNull)
      ?.$2;
}

/// "192.168.0.15" -> "192.168.0" (prefixo da rede /24).
String subnet24(String ip) => ip.substring(0, ip.lastIndexOf('.'));

/// O erro de uma conexão em palavras; o texto técnico do sistema não ajuda quem está na tela.
String networkErrorText(Object e) => switch (e) {
  TimeoutException() || SocketException(osError: OSError()) => currentL10n.netUnreachable,
  SocketException(:final message) || HttpException(:final message) || FormatException(:final message) => message,
  _ => '$e',
};
