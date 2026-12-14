import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/network/device_link.dart';
import 'package:nexa_files/network/ftp_server.dart';
import 'package:nexa_files/network/nearby_share.dart';
import 'package:nexa_files/network/remote_fs.dart';
import 'package:nexa_files/network/sftp_webdav.dart';

void main() {
  late Directory root;
  late LinkHost host;
  LinkPermit? answer;
  final asked = <String>[];

  setUp(() async {
    root = await Directory.systemTemp.createTemp('nexa_link');
    await File('${root.path}/foto.txt').writeAsString('oi');
    asked.clear();
    host = LinkHost(
      name: 'PC',
      ask: (r, _) async {
        asked.add(r.name);
        return answer;
      },
    );
    await host.start(udpPort: 0);
  });

  tearDown(() async {
    await host.hide();
    await host.stopSharing();
    await root.delete(recursive: true);
  });

  Future<LinkAccess> ask() =>
      requestAccess(NearbyPeer('PC', '127.0.0.1', host.port!), myName: 'Celular', client: HttpClient());

  Future<RemoteFs> open(LinkAccess a) => RemoteFs.connect(
    RemoteServer(kind: RemoteKind.ftp, host: '127.0.0.1', port: a.port, user: FtpServer.user),
    a.password,
    checkHostKey: (_) async => false,
  );

  test('permitido: abre a pasta, mas sem poder alterar', () async {
    answer = LinkPermit(root.path, canWrite: false);
    final fs = await open(await ask());
    expect(asked, ['Celular']);
    expect(host.guests.map((g) => g.name), ['Celular']);
    final files = await fs.list('/');
    expect(files.map((e) => e.name), ['foto.txt']);
    await expectLater(() async {
      await fs.delete(files.single);
      if (!File('${root.path}/foto.txt').existsSync()) return;
      throw 'continua lá';
    }(), throwsA(anything));
    expect(File('${root.path}/foto.txt').existsSync(), isTrue);
    await fs.close();
  });

  test('permitido com alteração: apaga', () async {
    answer = LinkPermit(root.path, canWrite: true);
    final fs = await open(await ask());
    await fs.delete((await fs.list('/')).single);
    expect(File('${root.path}/foto.txt').existsSync(), isFalse);
    await fs.close();
  });

  test('um segundo aparelho não derruba o primeiro, e dá para cortar só um', () async {
    answer = LinkPermit(root.path, canWrite: false);
    final first = await open(await ask());
    final second = await requestAccess(
      NearbyPeer('PC', '127.0.0.2', host.port!),
      myName: 'Tablet',
      client: HttpClient()
        ..connectionFactory = (uri, _, _) =>
            Socket.startConnect(uri.host, uri.port, sourceAddress: InternetAddress('127.0.0.2')),
    );
    expect(host.guests.map((g) => g.name), ['Celular', 'Tablet']);
    expect(await first.list('/'), hasLength(1));
    await host.stopSharing(host.guests.last);
    expect(host.guests.map((g) => g.name), ['Celular']);
    expect(await first.list('/'), hasLength(1));
    await expectLater(Socket.connect('127.0.0.1', second.port), throwsA(isA<SocketException>()));
    await first.close();
  });

  test('recusado: avisa, não abre nada e não pergunta de novo em seguida', () async {
    answer = null;
    await expectLater(ask(), throwsA(isA<NearbyRejected>()));
    await expectLater(ask(), throwsA(isA<NearbyRejected>()));
    expect(asked, hasLength(1));
    expect(host.guests, isEmpty);
  });

  test('quem deu acesso pode pedir de volta na mesma conexão', () async {
    final phoneFiles = await Directory.systemTemp.createTemp('nexa_link_cel');
    addTearDown(() => phoneFiles.delete(recursive: true));
    await File('${phoneFiles.path}/camera.txt').writeAsString('x');
    final phone = LinkHost(name: 'Celular', ask: (_, _) async => LinkPermit(phoneFiles.path, canWrite: false));
    await phone.start(udpPort: 0);
    addTearDown(() async {
      await phone.hide();
      await phone.stopSharing();
    });
    answer = LinkPermit(root.path, canWrite: false);
    final pc = NearbyPeer('PC', '127.0.0.1', host.port!);
    final toPc = await open(await requestAccess(pc, myName: 'Celular', client: HttpClient(), myPort: phone.port));
    final back = host.guests.single.peer!;
    final toPhone = await open(await requestAccess(back, myName: 'PC', client: HttpClient()));
    expect((await toPhone.list('/')).single.name, 'camera.txt');
    expect((await toPc.list('/')).single.name, 'foto.txt');
    await toPhone.close();
    await toPc.close();
  });

  test('sair e entrar de novo não pergunta outra vez', () async {
    answer = LinkPermit(root.path, canWrite: false);
    final access = await ask();
    for (var i = 0; i < 3; i++) {
      final fs = await open(access);
      expect(await fs.list('/'), hasLength(1));
      await fs.close();
    }
    expect(asked, hasLength(1));
  });

  test('trocar o nome vale na hora para quem procurar', () async {
    final probe = await RawDatagramSocket.bind('127.0.0.1', 0);
    final free = probe.port;
    probe.close();
    final pc = LinkHost(name: 'DESKTOP-1', ask: (_, _) async => null);
    await pc.start(udpPort: free);
    addTearDown(pc.hide);
    final me = await RawDatagramSocket.bind('127.0.0.1', 0);
    addTearDown(me.close);
    final answers = me.where((e) => e == RawSocketEvent.read).map((_) => utf8.decode(me.receive()!.data));
    final names = StreamIterator(answers.map((a) => (jsonDecode(a) as Map)['name']));
    for (final name in ['DESKTOP-1', 'PC da sala']) {
      pc.name = name;
      me.send(utf8.encode(linkProbe), InternetAddress('127.0.0.1'), free);
      expect(await names.moveNext().timeout(const Duration(seconds: 5)), isTrue);
      expect(names.current, name);
    }
  });

  test('parar de compartilhar derruba o acesso', () async {
    answer = LinkPermit(root.path, canWrite: false);
    final access = await ask();
    await host.stopSharing();
    await expectLater(open(access), throwsA(anything));
  });

  test('servidor liberado só para um aparelho ignora os outros', () async {
    final ftp = FtpServer(root.path, onlyFrom: '192.168.0.99');
    await ftp.start(host: '127.0.0.1');
    await expectLater(open(LinkAccess(ftp.port!, ftp.password)), throwsA(anything));
    await ftp.stop();
  });

  test('SFTP apontado para um FTP falha em vez de girar para sempre', () async {
    final ftp = FtpServer(root.path);
    await ftp.start(host: '127.0.0.1');
    await expectLater(
      SftpFs.connect(host: '127.0.0.1', port: ftp.port, user: 'x', password: 'y', checkHostKey: (_) async => true),
      throwsA(anything),
    );
    await ftp.stop();
  }, timeout: const Timeout(Duration(seconds: 40)));
}
