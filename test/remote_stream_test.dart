import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/network/drive_fs.dart';
import 'package:nexa_files/network/ftp_range.dart';
import 'package:nexa_files/network/ftp_server.dart';
import 'package:nexa_files/network/media_server.dart';
import 'package:nexa_files/network/remote_fs.dart';
import 'package:nexa_files/network/remote_stream.dart';
import 'package:nexa_files/network/sftp_webdav.dart';

class _Fake implements RangeReader {
  final asked = <(int, int)>[];
  bool fail = false;

  @override
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end) async {
    asked.add((start, end));
    if (fail) throw const FileSystemException('caiu');
    return Stream.value(utf8.encode('0123456789').sublist(start, end + 1));
  }
}

Future<(int, String, HttpHeaders)> _get(String url, [String? range]) async {
  final client = HttpClient();
  try {
    final req = await client.getUrl(Uri.parse(url));
    if (range != null) req.headers.set('range', range);
    final res = await req.close();
    return (res.statusCode, await utf8.decoder.bind(res).join(), res.headers);
  } finally {
    client.close(force: true);
  }
}

void main() {
  const video = RemoteEntry(path: '/Meus vídeos/a b#1.mp4', isDir: false, size: 10);

  test('pede ao servidor remoto só o trecho que o player quer', () async {
    final fs = _Fake();
    final server = RemoteStreamServer(fs);
    addTearDown(server.close);
    final url = await server.publish(video);

    final (status, body, headers) = await _get(url, 'bytes=4-6');
    expect((status, body), (206, '456'));
    expect(headers.value('content-range'), 'bytes 4-6/10');
    expect(headers.contentType?.mimeType, 'video/mp4');
    expect(fs.asked, [(4, 6)]);

    expect((await _get(url)).$2, '0123456789');
    expect((await _get(url, 'bytes=50-')).$1, 416);
  });

  test('só atende em 127.0.0.1 e com o segredo do endereço', () async {
    final fs = _Fake();
    final server = RemoteStreamServer(fs);
    addTearDown(server.close);
    final uri = Uri.parse(await server.publish(video));
    expect(uri.host, '127.0.0.1');
    expect((await _get(uri.replace(pathSegments: ['errado', 'a.mp4']).toString())).$1, 404);
    expect((await _get(uri.replace(path: '/').toString())).$1, 404);
    expect(fs.asked, isEmpty);
  });

  test('endereço malformado recebe 404 e não derruba o servidor (nem o da TV)', () async {
    final server = RemoteStreamServer(_Fake());
    final tv = MediaServer();
    addTearDown(server.close);
    addTearDown(tv.close);
    final good = await server.publish(video);
    for (final url in [good, await tv.publish('pubspec.yaml', host: '127.0.0.1')]) {
      final socket = await Socket.connect('127.0.0.1', Uri.parse(url).port);
      socket.write('GET /%FF/a HTTP/1.1\r\nhost: x\r\nconnection: close\r\n\r\n');
      final reply = await utf8.decoder.bind(socket).join().timeout(const Duration(seconds: 5));
      expect(reply, startsWith('HTTP/1.1 404'));
      socket.destroy();
    }
    expect((await _get(good)).$1, 200);
  });

  test('falha do servidor remoto vira erro, não arquivo vazio', () async {
    final server = RemoteStreamServer(_Fake()..fail = true);
    addTearDown(server.close);
    expect((await _get(await server.publish(video), 'bytes=0-3')).$1, 500);
  });

  test('FTP do próprio app: lê do meio, cancela no meio e não aceita envio do meio', () async {
    final dir = await Directory.systemTemp.createTemp('nexa_ftp_range');
    addTearDown(() => dir.delete(recursive: true));
    final data = List.generate(3000000, (i) => (i * 7 + i ~/ 251) & 255);
    await File('${dir.path}/vídeo 1.mp4').writeAsBytes(data);
    final ftp = FtpServer(dir.path);
    await ftp.start(host: '127.0.0.1');
    addTearDown(ftp.stop);
    final server = RemoteServer(kind: RemoteKind.ftp, host: '127.0.0.1', port: ftp.port, user: FtpServer.user);
    Future<List<int>> read(int a, int b) async => [
      await for (final c in await ftpRange(server, ftp.password, '/vídeo 1.mp4', a, b)) ...c,
    ];
    expect(await read(0, 9), data.sublist(0, 10));
    expect(await read(2000000, 2099999), data.sublist(2000000, 2100000));
    expect(await read(2999999, 2999999), data.sublist(2999999));
    // Mais cancelamentos que o limite de sessões: se alguma ficasse presa, a última seria recusada.
    for (var i = 0; i < FtpServer.maxSessions + 2; i++) {
      await (await ftpRange(server, ftp.password, '/vídeo 1.mp4', i, 2999999)).first;
    }
    expect(await read(5, 6), data.sublist(5, 7));
    await expectLater(ftpRange(server, 'errada', '/vídeo 1.mp4', 0, 1), throwsA(isA<FileSystemException>()));

    final s = await Socket.connect('127.0.0.1', ftp.port!);
    s.write('USER ${FtpServer.user}\r\nPASS ${ftp.password}\r\nREST 5\r\nSTOR vídeo 1.mp4\r\n');
    final replies = utf8.decoder.bind(s).transform(const LineSplitter());
    expect(await replies.firstWhere((l) => l.startsWith('5')), startsWith('551 '));
    s.destroy();
    expect(await File('${dir.path}/vídeo 1.mp4').length(), data.length);
  });

  test('miniatura do Drive: a chave da conta só vai para endereços do Google', () async {
    var asked = 0;
    final drive = DriveFs(({stale}) async {
      asked++;
      throw const FileSystemException('sem chave');
    });
    addTearDown(drive.close);
    RemoteEntry photo(String? thumb) => RemoteEntry(path: '/a.jpg', isDir: false, size: 1, thumb: thumb);
    for (final bad in [
      null,
      'http://lh3.googleusercontent.com/x',
      'https://exemplo.com/x',
      'https://googleusercontent.com.exemplo.com/x',
      'https://falsogoogleusercontent.com/x',
    ]) {
      expect(await drive.thumbnail(photo(bad)), isNull);
    }
    expect(asked, 0);
    expect(await drive.thumbnail(photo('https://lh3.googleusercontent.com/x')), isNull);
    expect(asked, 1);
  });

  test('servidor que não entrega o fim do arquivo é percebido antes de abrir o player', () async {
    final ok = RemoteStreamServer(_Fake());
    final bad = RemoteStreamServer(_Fake()..fail = true);
    addTearDown(ok.close);
    addTearDown(bad.close);
    expect(await canSeek(await ok.publish(video), video.size), isTrue);
    expect(await canSeek(await bad.publish(video), video.size), isFalse);
  });

  // Servidores de verdade: NEXA_RANGE = "tipo|endereço|porta|usuário|senha|/caminho|cópia local", separados por ";".
  for (final spec in (Platform.environment['NEXA_RANGE'] ?? '').split(';').where((s) => s.isNotEmpty)) {
    final [kind, host, port, user, password, path, local] = spec.split('|');
    test('$kind de verdade: trechos iguais aos do arquivo', () async {
      final server = RemoteServer(
        kind: RemoteKind.values.byName(kind),
        host: host,
        port: int.tryParse(port),
        user: user,
      );
      // A biblioteca de SMB só usa a porta 445, que exige administrador: aqui ela é desviada para a do teste.
      final fs = await IOOverrides.runZoned(
        () => RemoteFs.connect(server, password, checkHostKey: (_) => true),
        socketConnect: (host, p, {sourceAddress, sourcePort = 0, timeout}) =>
            Zone.root.run(() => Socket.connect(host, p == 445 ? int.parse(port) : p, timeout: timeout)),
      );
      final data = await File(local).readAsBytes();
      final entry = (await fs.list(remoteParent(path))).firstWhere((e) => e.path == path);
      expect(entry.size, data.length);
      for (final (a, b) in [(0, 0), (0, 99999), (1234567, 3456789), (data.length - 1, data.length - 1)]) {
        final got = [await for (final c in await (fs as RangeReader).readRange(entry, a, b)) ...c];
        expect(got.length, b - a + 1);
        expect(got, data.sublist(a, b + 1));
      }
      await (await (fs as RangeReader).readRange(entry, 10, data.length - 1)).first; // cancelado no meio
      final clock = Stopwatch()..start();
      var n = 0;
      await for (final c in await (fs as RangeReader).readRange(entry, 0, data.length - 1)) {
        n += c.length;
      }
      expect(n, data.length);
      // ignore: avoid_print
      print('$kind: ${(n / 1e6 / (clock.elapsedMilliseconds / 1000)).toStringAsFixed(1)} MB/s');
      await fs.close();
    });
  }

  test('WebDAV: lê o trecho, e recusa servidor que ignora o pedido e manda do começo', () async {
    var ranges = true;
    final web = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => web.close(force: true));
    web.listen((req) {
      final res = req.response;
      if (ranges) {
        expect(req.headers.value('range'), 'bytes=4-6');
        res.statusCode = 206;
        res.write('456');
      } else {
        res.write('0123456789');
      }
      res.close();
    });
    final fs = WebDavFs('http://127.0.0.1:${web.port}', 'u', 'p');
    addTearDown(fs.close);
    expect(await utf8.decoder.bind(await fs.readRange(video, 4, 6)).join(), '456');
    ranges = false;
    await expectLater(fs.readRange(video, 4, 6), throwsA(isA<HttpException>()));
  });
}
