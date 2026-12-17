import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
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

  test('cofre e lixeira ficam fora do FTP', () async {
    await File('${root.path}/.NexaTrash/x1/foto.jpg').create(recursive: true);
    await File('${root.path}/.NexaVault/vault.json').create(recursive: true);
    final ftp = client();
    await ftp.connect();
    final names = (await ftp.listDirectoryContent()).map((e) => e.name).toSet();
    expect(names, contains('a.txt'));
    expect(names, isNot(contains('.NexaTrash')));
    expect(names, isNot(contains('.NexaVault')));
    expect(await ftp.changeDirectory('.NexaTrash'), isFalse);
    expect((await ftp.sendCustomCommand('RETR .NexaTrash/x1/foto.jpg')).code, 550);
    expect((await ftp.sendCustomCommand('DELE /.nexatrash/x1/foto.jpg')).code, 550);
    expect((await ftp.sendCustomCommand('RMD .NexaTrash')).code, 550);
    expect(File('${root.path}/.NexaTrash/x1/foto.jpg').existsSync(), isTrue);
    await ftp.disconnect();
  });

  // Entra e abre uma conexão de dados para [command], sem cliente FTP: dá para parar no meio.
  Future<(Socket ctrl, Socket data)> startTransfer(FtpServer server, String command) async {
    final ctrl = await Socket.connect('127.0.0.1', server.port!);
    final lines = StreamIterator(ctrl.map(String.fromCharCodes).transform(const LineSplitter()));
    Future<String> say(String? text) async {
      if (text != null) ctrl.write('$text\r\n');
      await lines.moveNext();
      return lines.current;
    }

    await say(null);
    await say('USER ${FtpServer.user}');
    await say('PASS ${server.password}');
    final port = int.parse(RegExp(r'\|\|\|(\d+)\|').firstMatch(await say('EPSV'))!.group(1)!);
    ctrl.write('$command\r\n');
    final data = await Socket.connect('127.0.0.1', port);
    expect(await lines.moveNext(), isTrue);
    expect(lines.current, startsWith('150'));
    return (ctrl, data);
  }

  test('parar o servidor corta o download e o envio em andamento', () async {
    final dir = await Directory.systemTemp.createTemp('nexa_ftp_stop');
    addTearDown(() => dir.delete(recursive: true));
    const size = 64 * 1024 * 1024;
    await File('${dir.path}/grande.bin').writeAsBytes(Uint8List(size));
    await File('${dir.path}/antigo.txt').writeAsString('original');

    var server = FtpServer(dir.path);
    await server.start(host: '127.0.0.1');
    final (c1, down) = await startTransfer(server, 'RETR grande.bin');
    var got = 0;
    final ended = Completer<void>();
    late final StreamSubscription<Uint8List> sub;
    sub = down.listen(
      (b) {
        got += b.length;
        sub.pause(Future<void>.delayed(const Duration(milliseconds: 50))); // rede lenta
      },
      onError: (_) => ended.isCompleted ? null : ended.complete(),
      onDone: () => ended.isCompleted ? null : ended.complete(),
    );
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await server.stop();
    await ended.future.timeout(const Duration(seconds: 10));
    expect(got, lessThan(size));
    c1.destroy();

    server = FtpServer(dir.path);
    await server.start(host: '127.0.0.1');
    final (c2, up) = await startTransfer(server, 'STOR antigo.txt');
    up.done.ignore();
    up.add(utf8.encode('pela metade'));
    await up.flush();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await server.stop();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(await File('${dir.path}/antigo.txt').readAsString(), 'original');
    expect(dir.listSync().where((e) => e.path.endsWith('.nexa-tmp')), isEmpty);
    up.destroy();
    c2.destroy();
  });

  test('senha errada é recusada', () async {
    final ftp = client(pass: 'errada');
    await expectLater(ftp.connect(), throwsA(anything));
  });
}
