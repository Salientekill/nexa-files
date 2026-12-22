import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ftpconnect/ftpconnect.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/saf.dart';
import 'package:nexa_files/network/ftp_server.dart';
import 'package:nexa_files/network/wifi_server.dart';

import 'fake_saf.dart';

// Android/data pelos servidores: o File comum diz "não existe" para tudo ali, e só o SAF enxerga. Aqui o caminho
// /storage/emulated/0 não existe de verdade, então o que passar por File falha como no aparelho.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null; // o binding de teste troca o HttpClient por um que só responde 400
  late Directory tmp;
  late FakeSaf saf;
  const app = '/storage/emulated/0/Android/data/com.game';
  // Maior que um pedaço de leitura e sem alinhar com ele: pega erro de emenda.
  final big = Uint8List.fromList(List.generate(safChunk * 2 + 12345, (i) => (i * 31 + i ~/ 251) % 256));

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('saf_srv_');
    final dir = Directory('${tmp.path}/Android/data/com.game/files')..createSync(recursive: true);
    File('${dir.path}/save.bin').writeAsBytesSync(big);
    File('${dir.path}/vazio.txt').createSync();
    saf = FakeSaf(tmp.path);
    debugSafState(grants: ['primary:Android/data/com.game']);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('nexa/saf'),
      saf.handle,
    );
  });

  tearDown(() {
    debugSafState();
    tmp.deleteSync(recursive: true);
  });

  test('FTP: entra, lista, dá tamanho e data, baixa inteiro e retoma do meio', () async {
    final server = FtpServer(app);
    await server.start(port: 0, host: '127.0.0.1');
    addTearDown(server.stop);
    final ftp = FTPConnect('127.0.0.1', port: server.port!, user: FtpServer.user, pass: server.password, timeout: 10);
    await ftp.connect();
    expect(await ftp.changeDirectory('nao-existe'), isFalse);
    expect(await ftp.changeDirectory('files/save.bin'), isFalse);
    expect(await ftp.changeDirectory('files'), isTrue);
    expect((await ftp.listDirectoryContent()).map((e) => e.name).toSet(), {'save.bin', 'vazio.txt'});
    expect((await ftp.sendCustomCommand('SIZE save.bin')).message, contains('${big.length}'));
    expect((await ftp.sendCustomCommand('MDTM save.bin')).code, 213);
    expect((await ftp.sendCustomCommand('RETR nada.bin')).code, 550);
    expect((await ftp.sendCustomCommand('RETR /files')).code, 550);

    final down = File('${tmp.path}/down.bin');
    expect(await ftp.downloadFile('save.bin', down), isTrue);
    expect(sha(down.readAsBytesSync()), sha(big));
    expect(await ftp.downloadFile('vazio.txt', down), isTrue);
    expect(down.lengthSync(), 0);

    const at = safChunk + 7;
    expect(await retr(server, 'files/save.bin', at), big.sublist(at));
    await ftp.disconnect();
  });

  test('Wi-Fi: lista e baixa com o tamanho certo; o que não existe dá 404', () async {
    final server = WifiServer(app);
    await server.start(port: 0);
    final http = HttpClient();
    addTearDown(() async {
      http.close(force: true);
      await server.stop();
    });
    Future<(HttpClientResponse, List<int>)> get(String action, String rel) async {
      final u = Uri(
        scheme: 'http',
        host: '127.0.0.1',
        port: server.port,
        path: '/${server.token}/$action',
        queryParameters: {'p': rel},
      );
      final res = await (await http.getUrl(u)).close();
      return (res, [await for (final b in res) ...b]);
    }

    final (page, html) = await get('', 'files');
    expect(page.statusCode, HttpStatus.ok);
    expect(utf8.decode(html), contains('save.bin'));
    final (dl, body) = await get('dl', 'files/save.bin');
    expect(dl.statusCode, HttpStatus.ok);
    expect(dl.contentLength, big.length);
    expect(sha(body), sha(big));
    expect((await get('dl', 'files/nada.bin')).$1.statusCode, HttpStatus.notFound);
    expect((await get('dl', 'files')).$1.statusCode, HttpStatus.notFound);
    expect((await get('dl', '../com.outro/x')).$1.statusCode, HttpStatus.forbidden);
  });

  test('sem permissão na pasta, nada é servido', () async {
    debugSafState(grants: const []);
    expect(await statEntry('$app/files/save.bin'), isNull);
    expect(await statFile('$app/files/save.bin'), isNull);
    expect(saf.calls, isNot(contains('read')));
  });
}

String sha(List<int> b) => '${b.length}:${Object.hashAll(b)}';

/// RETR começando em [at] (REST), sem cliente FTP: o do pacote não expõe a retomada.
Future<List<int>> retr(FtpServer server, String path, int at) async {
  final ctrl = await Socket.connect('127.0.0.1', server.port!);
  final lines = StreamQueueLines(ctrl);
  await lines.next();
  Future<String> say(String t) {
    ctrl.write('$t\r\n');
    return lines.next();
  }

  await say('USER ${FtpServer.user}');
  await say('PASS ${server.password}');
  final port = int.parse(RegExp(r'\|\|\|(\d+)\|').firstMatch(await say('EPSV'))!.group(1)!);
  await say('REST $at');
  ctrl.write('RETR $path\r\n');
  final data = await Socket.connect('127.0.0.1', port);
  final out = [await for (final b in data) ...b];
  expect(await lines.next(), startsWith('150'));
  expect(await lines.next(), startsWith('226'));
  await say('QUIT');
  await ctrl.close();
  return out;
}

class StreamQueueLines {
  StreamQueueLines(Socket s) : _it = StreamIterator(utf8.decoder.bind(s).transform(const LineSplitter()));
  final StreamIterator<String> _it;
  Future<String> next() async {
    await _it.moveNext();
    return _it.current;
  }
}
