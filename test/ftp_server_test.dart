import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ftpconnect/ftpconnect.dart';
import 'package:nexa_files/network/ftp_server.dart';

void main() {
  late Directory root, local;
  late FtpServer server;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ftp_root');
    local = await Directory.systemTemp.createTemp('ftp_local');
    await File('${root.path}/a.txt').writeAsString('olá ftp');
    await Directory('${root.path}/pasta').create();
    server = FtpServer(root.path);
    await server.start(port: 0, host: '127.0.0.1');
  });

  tearDown(() async {
    await server.stop();
    await root.delete(recursive: true);
    await local.delete(recursive: true);
  });

  FTPConnect client({String? pass}) =>
      FTPConnect('127.0.0.1', port: server.port!, user: FtpServer.user, pass: pass ?? server.password, timeout: 10);

  test('login, listagem, download, upload, pasta, renomear e apagar', () async {
    final ftp = client();
    expect(await ftp.connect(), isTrue);
    final names = (await ftp.listDirectoryContent()).map((e) => e.name).toSet();
    expect(names, containsAll(['a.txt', 'pasta']));

    final down = File('${local.path}/a.txt');
    expect(await ftp.downloadFile('a.txt', down), isTrue);
    expect(await down.readAsString(), 'olá ftp');

    final up = File('${local.path}/novo.bin')..writeAsBytesSync(List.generate(70000, (i) => i % 251));
    expect(await ftp.changeDirectory('pasta'), isTrue);
    expect(await ftp.uploadFile(up), isTrue);
    expect(File('${root.path}/pasta/novo.bin').readAsBytesSync(), up.readAsBytesSync());

    expect(await ftp.makeDirectory('sub'), isTrue);
    expect(await ftp.rename('novo.bin', 'sub/renomeado.bin'), isTrue);
    expect(File('${root.path}/pasta/sub/renomeado.bin').existsSync(), isTrue);
    expect(await ftp.deleteFile('sub/renomeado.bin'), isTrue);
    expect(await ftp.deleteEmptyDirectory('sub'), isTrue);
    expect(Directory('${root.path}/pasta/sub').existsSync(), isFalse);
    await ftp.disconnect();
  });

  test('não sai da pasta compartilhada', () async {
    final ftp = client();
    await ftp.connect();
    await ftp.changeDirectory('../..');
    expect(await ftp.currentDirectory(), '/');
    expect((await ftp.sendCustomCommand('RNFR /')).code, 550);
    expect((await ftp.sendCustomCommand('MKD /')).code, 550);
    expect((await ftp.sendCustomCommand('RETR /')).code, 550);
    await ftp.disconnect();
  });

  test('senha errada é recusada', () async {
    final ftp = client(pass: 'errada');
    await expectLater(ftp.connect(), throwsA(anything));
  });
}
