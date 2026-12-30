import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/network/wifi_server.dart';

// O servidor Wi-Fi de ponta a ponta, por HTTP de verdade: só o resolve() tinha teste.
void main() {
  late Directory root;
  late WifiServer server;
  late HttpClient http;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('nexa_wifi');
    await File('${root.path}/a.txt').writeAsString('olá wi-fi');
    await File('${root.path}/docs/b.txt').create(recursive: true);
    await File('${root.path}/.NexaTrash/x1/foto.jpg').create(recursive: true);
    server = WifiServer(root.path);
    await server.start(port: 0);
    http = HttpClient();
  });

  tearDown(() async {
    http.close(force: true);
    await server.stop();
    await root.delete(recursive: true);
  });

  Uri url(String path, [String? rel]) => Uri(
    scheme: 'http',
    host: '127.0.0.1',
    port: server.port,
    path: path,
    queryParameters: rel == null ? null : {'p': rel},
  );

  Future<(int, String, HttpHeaders)> get(Uri u) async {
    final res = await (await http.getUrl(u)).close();
    return (res.statusCode, await utf8.decoder.bind(res).join(), res.headers);
  }

  Future<int> upload(String rel, Map<String, List<int>> files) async {
    const boundary = 'nexa-test-boundary';
    final body = BytesBuilder();
    for (final MapEntry(key: name, value: bytes) in files.entries) {
      body
        ..add(utf8.encode('--$boundary\r\nContent-Disposition: form-data; name="f"; filename="$name"\r\n'))
        ..add(utf8.encode('Content-Type: application/octet-stream\r\n\r\n'))
        ..add(bytes)
        ..add(utf8.encode('\r\n'));
    }
    body.add(utf8.encode('--$boundary--\r\n'));
    final req = await http.postUrl(url('/${server.token}/upload', rel));
    req.followRedirects = false;
    req.headers.contentType = ContentType('multipart', 'form-data', parameters: {'boundary': boundary});
    req.add(body.takeBytes());
    final res = await req.close();
    await res.drain<void>();
    return res.statusCode;
  }

  test('sem o token certo não responde nada', () async {
    expect((await get(url('/'))).$1, HttpStatus.notFound);
    expect((await get(url('/errado/', ''))).$1, HttpStatus.notFound);
    expect((await get(url('/errado/dl', 'a.txt'))).$1, HttpStatus.notFound);
    expect((await get(url('/${server.token}/', ''))).$1, HttpStatus.ok);
  });

  test('lista a pasta, baixa o arquivo e não mostra a lixeira', () async {
    final (code, html, _) = await get(url('/${server.token}/', ''));
    expect(code, HttpStatus.ok);
    expect(html, contains('a.txt'));
    expect(html, contains('docs'));
    expect(html, isNot(contains('NexaTrash')));

    final (dl, body, headers) = await get(url('/${server.token}/dl', 'a.txt'));
    expect(dl, HttpStatus.ok);
    expect(body, 'olá wi-fi');
    expect(headers.value('content-disposition'), contains("filename*=UTF-8''a.txt"));
    expect((await get(url('/${server.token}/dl', 'nao-existe.txt'))).$1, HttpStatus.notFound);
  });

  test('nome de arquivo com HTML aparece escapado na listagem', () async {
    if (Platform.isWindows) return; // o Windows não aceita < > em nomes
    await File('${root.path}/<img src=x onerror=alert(1)>.txt').writeAsString('x');
    final (_, html, _) = await get(url('/${server.token}/', ''));
    expect(html, isNot(contains('<img src=x')));
    expect(html, contains('&lt;img src=x onerror=alert(1)&gt;.txt'));
  });

  test('não sai da pasta compartilhada nem entra na lixeira, por nenhuma ação', () async {
    final fora = File('${root.parent.path}/nexa_fora_${root.path.hashCode}.txt')..writeAsStringSync('segredo');
    addTearDown(fora.deleteSync);
    for (final rel in ['../${fora.uri.pathSegments.last}', 'docs/../../x', '.NexaTrash/x1/foto.jpg', '.nexatrash']) {
      expect((await get(url('/${server.token}/', rel))).$1, HttpStatus.forbidden, reason: rel);
      expect((await get(url('/${server.token}/dl', rel))).$1, HttpStatus.forbidden, reason: rel);
      expect(await upload(rel, {'z.txt': utf8.encode('z')}), HttpStatus.forbidden, reason: rel);
    }
    expect(File('${root.path}/.NexaTrash/x1/z.txt').existsSync(), isFalse);
  });

  test('envio: fica na pasta pedida, só com o nome (sem caminho), e não sobrescreve', () async {
    expect(
      await upload('docs', {
        'novo.txt': utf8.encode('um'),
        '../../escapou.txt': utf8.encode('dois'), // navegador antigo/malicioso mandando caminho
        'b.txt': utf8.encode('não sobrescreve'),
      }),
      HttpStatus.seeOther,
    );
    expect(File('${root.path}/docs/novo.txt').readAsStringSync(), 'um');
    expect(File('${root.path}/docs/escapou.txt').readAsStringSync(), 'dois');
    expect(File('${root.path}/docs/b.txt').readAsStringSync(), ''); // o que já existia continua igual
    expect(File('${root.path}/docs/b (1).txt').readAsStringSync(), 'não sobrescreve');
    expect(File('${root.parent.path}/escapou.txt').existsSync(), isFalse);
    expect(File('${root.path}/escapou.txt').existsSync(), isFalse);
  });

  test('envio com nome inválido é ignorado e o resto entra', () async {
    expect(await upload('', {'..': utf8.encode('x'), 'ok.txt': utf8.encode('ok')}), HttpStatus.seeOther);
    expect(File('${root.path}/ok.txt').readAsStringSync(), 'ok');
    expect(root.listSync().map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last).toSet(), {
      'a.txt',
      'docs',
      '.NexaTrash',
      'ok.txt',
    });
  });

  test('envio não cria um arquivo com o nome do cofre ou da lixeira', () async {
    expect(await upload('', {'.NexaVault': utf8.encode('x'), 'ok.txt': utf8.encode('ok')}), HttpStatus.seeOther);
    expect(FileSystemEntity.typeSync('${root.path}/.NexaVault'), FileSystemEntityType.notFound);
    expect(File('${root.path}/ok.txt').existsSync(), isTrue);
  });

  test('envio sem multipart dá erro genérico, sem caminhos do aparelho', () async {
    final req = await http.postUrl(url('/${server.token}/upload', ''));
    req.write('lixo');
    final res = await req.close();
    final body = await utf8.decoder.bind(res).join();
    expect(res.statusCode, HttpStatus.internalServerError);
    expect(body, isNot(contains(root.path)));
  });

  test('modo "compartilhar o app" serve só o APK', () async {
    await server.stop();
    final apk = File('${root.path}/base.apk')..writeAsStringSync('apk');
    server = WifiServer('', apk: apk.path);
    await server.start(port: 0);
    final (code, body, headers) = await get(url('/${server.token}/${WifiServer.apkName}'));
    expect((code, body), (HttpStatus.ok, 'apk'));
    expect(headers.contentType?.mimeType, 'application/vnd.android.package-archive');
    expect((await get(url('/${server.token}/', ''))).$1, HttpStatus.notFound);
    expect((await get(url('/${server.token}/dl', 'a.txt'))).$1, HttpStatus.notFound);
  });

  test('parar o servidor fecha a porta', () async {
    final port = server.port!;
    await server.stop();
    expect(server.running, isFalse);
    await expectLater(Socket.connect('127.0.0.1', port), throwsA(isA<SocketException>()));
  });
}
