import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/network/ftp_range.dart';
import 'package:nexa_files/network/ftp_server.dart';
import 'package:nexa_files/network/remote_fs.dart';

/// Servidor FTPS mínimo: só o login. Guarda tudo que recebeu, para provar o que saiu do app.
Future<(SecureServerSocket, List<String>)> _ftps(Directory dir, String name) async {
  final key = '${dir.path}/$name.key', cert = '${dir.path}/$name.crt';
  final made = await Process.run('openssl', [
    ...['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '2', '-subj', '//CN=nas'],
    ...['-keyout', key, '-out', cert],
  ]);
  if (made.exitCode != 0) throw StateError('openssl: ${made.stderr}');
  final server = await SecureServerSocket.bind(
    '127.0.0.1',
    0,
    SecurityContext()
      ..useCertificateChain(cert)
      ..usePrivateKey(key),
  );
  final got = <String>[];
  server.listen((s) {
    s.write('220 ok\r\n');
    utf8.decoder.bind(s).transform(const LineSplitter()).listen((line) {
      got.add(line);
      s.write(line.startsWith('USER') ? '331 senha\r\n' : '230 ok\r\n');
    }, onError: (_) {});
  }, onError: (_) {}); // certificado recusado pelo app
  return (server, got);
}

bool get _hasOpenssl {
  try {
    return Process.runSync('openssl', ['version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

void main() {
  test('FTPS: certificado desconhecido só é aceito com a identidade confirmada, e a senha não sai antes', () async {
    final dir = await Directory.systemTemp.createTemp('nexa_ftps');
    addTearDown(() => dir.delete(recursive: true));
    final (nas, got) = await _ftps(dir, 'nas');
    addTearDown(nas.close);
    final server = RemoteServer(
      kind: RemoteKind.ftp,
      host: '127.0.0.1',
      port: nas.port,
      user: 'u',
      ftpSecurity: 'ftps',
    );

    String? shown;
    Future<RemoteFs> connect(String? trusted) => RemoteFs.connect(
      server,
      'segredo',
      checkHostKey: (fp) {
        shown = fp;
        return fp == trusted;
      },
    );
    await expectLater(connect(null), throwsA(isA<FileSystemException>()));
    expect(shown, startsWith('TLS SHA256:'));
    expect(got, isEmpty);

    final fs = await connect(shown);
    expect(got, contains('PASS segredo'));
    await fs.close();

    // Outro certificado no mesmo endereço: alguém no meio do caminho.
    got.clear();
    await expectLater(connect('TLS SHA256:00'), throwsA(isA<FileSystemException>()));
    await expectLater(ftpRange(server, 'segredo', '/a', 0, 1), throwsA(isA<HandshakeException>()));
    expect(got, isEmpty);
  }, skip: _hasOpenssl ? false : 'precisa do openssl para criar o certificado');

  test('FTP do app: muitas senhas erradas bloqueiam o endereço, mesmo em conexões novas', () async {
    final ftp = FtpServer(Directory.systemTemp.path, password: 'certa');
    await ftp.start(host: '127.0.0.1');
    addTearDown(ftp.stop);
    Future<String> login(String password) async {
      final s = await Socket.connect('127.0.0.1', ftp.port!);
      s.write('USER nexa\r\nPASS $password\r\n');
      final lines = utf8.decoder.bind(s).transform(const LineSplitter());
      final reply = await lines.firstWhere((l) => RegExp(r'^(230|530|421)').hasMatch(l));
      s.destroy();
      return reply.substring(0, 3);
    }

    // Em levas: o app atende no máximo 8 conexões por vez.
    for (var i = 0; i < 2; i++) {
      expect(
        await Future.wait([for (var j = 0; j < FtpServer.maxFailures ~/ 2; j++) login('errada')]),
        everyElement('530'),
      );
    }
    expect(await login('certa'), '421');
  });
}
