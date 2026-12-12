import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';

RemoteServer _roundTrip(RemoteServer s) =>
    RemoteServer.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);

void main() {
  test('opções de FTP, SMB e SFTP sobrevivem ao settings.json', () {
    final ftp = _roundTrip(const RemoteServer(kind: RemoteKind.ftp, host: 'h', ftpSecurity: 'ftpes', ftpActive: true));
    expect((ftp.ftpSecurity, ftp.ftpActive), ('ftpes', true));
    expect(_roundTrip(const RemoteServer(kind: RemoteKind.smb, host: 'h', domain: 'CASA')).domain, 'CASA');
    expect(_roundTrip(const RemoteServer(kind: RemoteKind.sftp, host: 'h', keyAuth: true)).keyAuth, isTrue);
  });

  test('servidor antigo ou valor inválido cai no padrão, sem segredos no JSON', () {
    final old = RemoteServer.fromJson(const {'kind': 'ftp', 'host': 'h', 'ftpSecurity': 'tls9'});
    expect((old.ftpSecurity, old.ftpActive, old.domain, old.keyAuth), ('ftp', false, '', false));
    final json = const RemoteServer(kind: RemoteKind.sftp, host: 'h', keyAuth: true).toJson();
    expect(json.keys, isNot(contains('ftpSecurity'))); // padrões não poluem o arquivo
  });

  test('pasta raiz do servidor FTP persiste', () {
    final s = Settings.fromJson(const {}).copyWith(ftpRoot: '/storage/emulated/0/Música');
    expect(Settings.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>).ftpRoot, s.ftpRoot);
    expect(Settings.fromJson(const {}).ftpRoot, '');
  });
}
