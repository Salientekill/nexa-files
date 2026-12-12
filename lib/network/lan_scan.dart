import 'dart:async';
import 'dart:io';

import '../core/app_state.dart';

// "Procurar na rede" (SCAN do ES): testa as portas dos serviços que o Nexa abre em cada
// endereço da rede /24 local e devolve os aparelhos encontrados.

const lanPorts = <int, RemoteKind>{445: RemoteKind.smb, 22: RemoteKind.sftp, 21: RemoteKind.ftp};

class LanHost {
  LanHost(this.ip);
  final String ip;
  String? name;
  final services = <RemoteKind>{};
}

/// Endereços a testar: a rede /24 de cada interface local (sem o próprio aparelho).
Future<List<String>> lanCandidates() async {
  final out = <String>{};
  for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
    for (final a in i.addresses.where((a) => !a.isLoopback && !a.isLinkLocal)) {
      final p = a.address.split('.');
      for (var n = 1; n < 255; n++) {
        final ip = '${p[0]}.${p[1]}.${p[2]}.$n';
        if (ip != a.address) out.add(ip);
      }
    }
  }
  return out.toList();
}

/// Testa [ips] × [ports] com no máximo [parallel] conexões ao mesmo tempo.
/// [onFound] é chamado sempre que um serviço novo aparece (para a lista crescer na tela).
Future<List<LanHost>> scanLan(
  List<String> ips, {
  Map<int, RemoteKind> ports = lanPorts,
  Duration timeout = const Duration(milliseconds: 400),
  int parallel = 96,
  void Function(LanHost host)? onFound,
  void Function(int done, int total)? onProgress,
  bool Function()? cancelled,
}) async {
  final hosts = <String, LanHost>{};
  final jobs = [for (final ip in ips) for (final port in ports.keys) (ip, port)];
  var next = 0, done = 0;
  Future<void> worker() async {
    while (next < jobs.length && !(cancelled?.call() ?? false)) {
      final (ip, port) = jobs[next++];
      try {
        final s = await Socket.connect(ip, port, timeout: timeout);
        s.destroy();
        final h = hosts.putIfAbsent(ip, () => LanHost(ip));
        h.services.add(ports[port]!);
        onFound?.call(h);
      } on Object {
        // porta fechada ou sem resposta
      }
      onProgress?.call(++done, jobs.length);
    }
  }

  await Future.wait([for (var i = 0; i < parallel; i++) worker()]);
  // Nomes (NetBIOS/DNS local) quando o roteador sabe: melhora "192.168.0.12" para "NAS-SALA".
  await Future.wait([
    for (final h in hosts.values)
      InternetAddress(h.ip)
          .reverse()
          .timeout(const Duration(seconds: 2))
          .then((a) => h.name = a.host == h.ip ? null : a.host)
          .catchError((_) => null),
  ]);
  return hosts.values.toList()..sort((a, b) => _ipNum(a.ip).compareTo(_ipNum(b.ip)));
}

int _ipNum(String ip) => ip.split('.').fold(0, (n, p) => n * 256 + (int.tryParse(p) ?? 0));
