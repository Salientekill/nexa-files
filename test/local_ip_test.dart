import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/network/nearby_share.dart';
import 'package:nexa_files/network/net_util.dart';

void main() {
  test('nomes repetidos são sinalizados, para a tela mostrar o endereço', () {
    const pc = NearbyPeer('PC', '192.168.0.4', 5000), copy = NearbyPeer('PC', '192.168.0.9', 5000);
    const phone = NearbyPeer('Celular', '192.168.0.7', 5000);
    expect([pc, copy, phone].map((p) => sharesName([pc, copy, phone], p)), [true, true, false]);
  });

  test('com WSL e VPN no PC, mostra o endereço do Wi-Fi', () {
    const wsl = ('vEthernet (WSL (Hyper-V firewall))', '172.27.240.1');
    const vpn = ('Radmin VPN', '26.33.195.13');
    expect(pickLocalIp([wsl, vpn, ('Wi-Fi', '192.168.0.4')]), '192.168.0.4');
    expect(pickLocalIp([vpn, ('wlan0', '10.0.0.7')]), '10.0.0.7');
    expect(pickLocalIp([wsl]), '172.27.240.1'); // melhor que nada
    expect(pickLocalIp([]), isNull);
  });
}
