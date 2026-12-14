import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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
