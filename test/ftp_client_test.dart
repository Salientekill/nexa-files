import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ftpconnect/ftpconnect.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/network/remote_fs.dart';

/// Servidor FTP de mentira: a pasta "alvo" lista o que [listing] disser; as outras, nada. Guarda os comandos.
Future<(ServerSocket, List<String>)> _server(List<String> listing) async {
  final control = await ServerSocket.bind('127.0.0.1', 0);
  final got = <String>[];
  control.listen((s) {
    ServerSocket? data;
    var cwd = '/';
    void say(String m) => s.write('$m\r\n');
    say('220 ok');
    utf8.decoder.bind(s).transform(const LineSplitter()).listen((line) async {
      got.add(line);
      final [verb, ...rest] = line.split(' ');
      switch (verb.toUpperCase()) {
        case 'USER':
          say('331 senha');
        case 'PWD':
          say('257 "$cwd"');
        case 'CWD':
          final to = rest.join(' ');
          cwd = to.startsWith('/') ? to : '$cwd/$to'.replaceAll('//', '/');
          say('250 ok');
        case 'EPSV' || 'PASV':
          data = await ServerSocket.bind('127.0.0.1', 0);
          final p = data!.port;
          say(verb == 'EPSV' ? '229 ok (|||$p|)' : '227 ok (127,0,0,1,${p >> 8},${p & 255})');
        case 'MLSD':
          say('150 ok');
          final d = await data!.first;
          d.write(cwd == '/alvo' ? listing.map((l) => '$l\r\n').join() : '');
          await d.flush();
          await d.close();
          say('226 ok');
        case 'PASS':
          say('230 ok');
        default:
          say('250 ok');
      }
    }, onError: (_) {});
  });
  return (control, got);
}

Future<FTPConnect> _client(ServerSocket server) async {
  final ftp = FTPConnect('127.0.0.1', port: server.port, user: 'u', pass: 'p');
  await ftp.connect();
  return ftp;
}

void main() {
  test('apagar pasta remota não sobe, não entra em link e não aceita nome com barra', () async {
    final (server, got) = await _server([
      'type=cdir; .',
      'type=pdir; ..',
      'type=file;size=1; a.txt',
      'type=OS.unix=slink; atalho',
      'type=dir; sub',
    ]);
    addTearDown(server.close);
    expect(await (await _client(server)).deleteDirectory('alvo'), isTrue);
    expect(got.where((c) => c.startsWith('DELE')), ['DELE a.txt', 'DELE atalho']);
    expect(got.where((c) => c.startsWith('RMD')), ['RMD sub', 'RMD alvo']);

    final (evil, sent) = await _server(['type=dir; ../fora']);
    addTearDown(evil.close);
    final ftp = await _client(evil);
    await expectLater(ftp.deleteDirectory('alvo'), throwsA(isA<FTPConnectException>()));
    expect(sent.where((c) => c.startsWith('DELE') || c.startsWith('RMD')), isEmpty);
  });

  test('exclusão que falha no meio não deixa a próxima acertar outra pasta', () async {
    final (server, got) = await _server(['type=dir; ../fora']);
    addTearDown(server.close);
    final fs = await RemoteFs.connect(
      RemoteServer(kind: RemoteKind.ftp, host: '127.0.0.1', port: server.port, user: 'u'),
      'p',
      checkHostKey: (_) => true,
    );
    await expectLater(fs.delete(const RemoteEntry(path: '/alvo', isDir: true)), throwsA(anything));
    await fs.delete(const RemoteEntry(path: '/foto.jpg', isDir: false));
    expect(got.sublist(got.length - 2), ['CWD /', 'DELE foto.jpg']);
  });

  test('nome com quebra de linha não vira outro comando', () async {
    final (server, got) = await _server(const []);
    addTearDown(server.close);
    final ftp = await _client(server);
    await expectLater(ftp.deleteFile('a\r\nDELE b'), throwsA(isA<FTPConnectException>()));
    expect(got.where((c) => c.startsWith('DELE')), isEmpty);
    expect(isSafeRemoteName('a\nb'), isFalse);
    expect(isSafeRemoteName('relatório 2026.pdf'), isTrue);
  });

  test("MLSD: nome com ';' e '=' chega inteiro", () {
    final e = FTPEntry.parse('type=file;size=5; a=b; c.txt', ListCommand.mlsd);
    expect((e.name, e.size, e.type), ('a=b; c.txt', 5, FTPEntryType.file));
  });
}
