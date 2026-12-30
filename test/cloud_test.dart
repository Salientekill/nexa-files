import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/network/cloud_auth.dart';
import 'package:nexa_files/network/dropbox_fs.dart';
import 'package:nexa_files/network/onedrive_fs.dart';
import 'package:nexa_files/network/remote_fs.dart';

/// Um serviço de mentira dentro do computador do teste: [answer] responde a cada pedido.
class _Fake {
  _Fake(this._server, this.answer) {
    _server.listen((req) async {
      final body = await req.fold(BytesBuilder(), (b, chunk) => b..add(chunk));
      asked.add('${req.method} ${req.requestedUri.path}');
      await answer(req, body.takeBytes());
      await req.response.close();
    });
  }
  static Future<_Fake> start(Future<void> Function(HttpRequest req, Uint8List body) answer) async =>
      _Fake(await HttpServer.bind(InternetAddress.loopbackIPv4, 0), answer);

  final HttpServer _server;
  final Future<void> Function(HttpRequest req, Uint8List body) answer;
  final asked = <String>[];

  Uri reroute(Uri u) => Uri.parse('http://127.0.0.1:${_server.port}${u.toString().substring(u.origin.length)}');
  Future<void> stop() => _server.close(force: true);
}

void _json(HttpRequest req, Object? j) {
  req.response.headers.contentType = ContentType.json;
  req.response.write(jsonEncode(j));
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('nuvens'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Uint8List noise(int n) {
    final r = Random(7);
    return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
  }

  group('Dropbox', () {
    test('caminhos, itens e cabeçalho', () {
      expect(dropboxApiPath('/'), '');
      expect(dropboxApiPath('/Pasta/a.txt'), '/Pasta/a.txt');
      final file = dropboxEntry({
        '.tag': 'file',
        'name': 'Foto.jpg',
        'path_display': '/fotos/Foto.jpg',
        'size': 1234,
        'server_modified': '2026-12-30T12:00:00Z',
      }, '/Fotos');
      expect(file?.path, '/Fotos/Foto.jpg', reason: 'a pasta fica como foi aberta');
      expect((file?.isDir, file?.size, file?.modified), (false, 1234, DateTime.utc(2026, 12, 30, 12)));
      expect(dropboxEntry({'.tag': 'folder', 'name': 'x'}, '/')?.path, '/x');
      expect(dropboxEntry({'.tag': 'deleted', 'name': 'x'}, '/'), isNull);
      final arg = dropboxApiArg({'path': '/Relatório 📄.txt'});
      expect(arg.codeUnits.every((c) => c < 127), isTrue);
      expect(jsonDecode(arg), {'path': '/Relatório 📄.txt'});
    });

    test('lista em páginas, renova o acesso vencido e espera quando pedem calma', () async {
      var busy = true;
      final fake = await _Fake.start((req, body) async {
        if (req.headers.value('authorization') != 'Bearer novo') {
          req.response.statusCode = 401;
        } else if (req.uri.path.endsWith('list_folder')) {
          if (busy) {
            busy = false;
            req.response.statusCode = 429;
            return req.response.headers.set('retry-after', '0');
          }
          expect(jsonDecode(utf8.decode(body))['path'], '');
          _json(req, {
            'entries': [
              {'.tag': 'file', 'name': 'b.txt', 'size': 1},
            ],
            'has_more': true,
            'cursor': 'c1',
          });
        } else {
          _json(req, {
            'entries': [
              {'.tag': 'folder', 'name': 'Zebra'},
              {'.tag': 'file', 'name': 'A.txt', 'size': 2},
            ],
            'has_more': false,
          });
        }
      });
      addTearDown(fake.stop);
      final fs = DropboxFs(({stale}) async => stale == null ? 'velho' : 'novo', reroute: fake.reroute);
      expect([for (final e in await fs.list('/')) e.path], ['/Zebra', '/A.txt', '/b.txt']);
      await fs.close();
    });

    test('envia em pedaços e continua um download', () async {
      final sent = BytesBuilder(), data = noise((8 << 20) * 2 + 5);
      final offsets = <int>[];
      final fake = await _Fake.start((req, body) async {
        final arg = jsonDecode(req.headers.value('dropbox-api-arg')!) as Map;
        if (req.uri.path.endsWith('/download')) {
          expect(req.headers.value('range'), 'bytes=3-');
          req.response
            ..statusCode = 206
            ..headers.set('content-range', 'bytes 3-5/6')
            ..add([4, 5, 6]);
          return;
        }
        sent.add(body);
        if (arg['cursor'] case final Map c) offsets.add(c['offset'] as int);
        if (req.uri.path.endsWith('/finish')) expect((arg['commit'] as Map)['path'], '/Vídeos/grande.bin');
        _json(req, {'session_id': 's1'});
      });
      addTearDown(fake.stop);
      final fs = DropboxFs(({stale}) async => 't', reroute: fake.reroute);
      final local = File(joinPath(tmp.path, 'grande.bin'))..writeAsBytesSync(data);
      var counted = 0;
      await fs.upload(local.path, '/Vídeos', onBytes: (n) => counted += n);
      expect(sent.takeBytes(), data);
      expect(counted, data.length);
      expect(offsets, [8 << 20, 16 << 20]);

      File(joinPath(tmp.path, 'x.bin')).writeAsBytesSync([1, 2, 3]);
      await fs.download(const RemoteEntry(path: '/x.bin', isDir: false, size: 6), tmp.path, resume: true);
      expect(File(joinPath(tmp.path, 'x.bin')).readAsBytesSync(), [1, 2, 3, 4, 5, 6]);
      await fs.close();
    });

    test('erro do serviço vira mensagem', () async {
      final fake = await _Fake.start((req, _) async {
        req.response.statusCode = 409;
        _json(req, {'error_summary': 'path/not_found/..'});
      });
      addTearDown(fake.stop);
      final fs = DropboxFs(({stale}) async => 't', reroute: fake.reroute);
      await expectLater(
        fs.delete(const RemoteEntry(path: '/x', isDir: false)),
        throwsA(isA<FileSystemException>().having((e) => e.message, 'message', 'Dropbox: path/not_found/..')),
      );
      await fs.close();
    });
  });

  group('OneDrive', () {
    test('endereços e itens', () {
      expect('${oneDriveUri('/', 'children')}', 'https://graph.microsoft.com/v1.0/me/drive/root/children');
      expect(
        '${oneDriveUri('/Fotos #1/50% ção.jpg', 'content')}',
        'https://graph.microsoft.com/v1.0/me/drive/root:/Fotos%20%231/50%25%20%C3%A7%C3%A3o.jpg:/content',
      );
      expect('${oneDriveUri('/a')}', 'https://graph.microsoft.com/v1.0/me/drive/root:/a');
      expect(oneDriveEntry({'name': 'x', 'folder': <String, Object>{}, 'size': 9}, '/P')?.size, 0);
      expect(oneDriveEntry({'name': 'notas', 'package': <String, Object>{}}, '/'), isNull);
    });

    test('baixa pelo endereço indicado sem mandar a chave da conta para ele', () async {
      late _Fake fake;
      fake = await _Fake.start((req, _) async {
        if (req.uri.path.endsWith('/content')) {
          expect(req.headers.value('authorization'), 'Bearer t');
          req.response
            ..statusCode = 302
            ..headers.set('location', 'https://arquivos.exemplo/abc');
          return;
        }
        expect(req.uri.path, '/abc');
        expect(req.headers.value('authorization'), isNull);
        expect(req.headers.value('range'), startsWith('bytes='));
        req.response
          ..statusCode = 206
          ..headers.set('content-range', 'bytes 1-2/3')
          ..add([8, 9]);
      });
      addTearDown(fake.stop);
      final fs = OneDriveFs(({stale}) async => 't', reroute: fake.reroute);
      const e = RemoteEntry(path: '/v.mp4', isDir: false, size: 3);
      for (var i = 0; i < 2; i++) {
        expect(await (await fs.readRange(e, 1, 2)).expand((b) => b).toList(), [8, 9]);
      }
      // O endereço serve para vários trechos: avançar um vídeo não pergunta de novo.
      expect(fake.asked.where((a) => a.endsWith('/content')).length, 1);
      await fs.close();
    });

    test('envio grande por sessão, pequeno e vazio direto', () async {
      final sent = BytesBuilder(), ranges = <String>[], data = noise(32 * 320 * 1024 + 10);
      final fake = await _Fake.start((req, body) async {
        if (req.uri.path.endsWith('createUploadSession')) {
          return _json(req, {'uploadUrl': 'https://envio.exemplo/s1'});
        }
        if (req.uri.path == '/s1') {
          expect(req.headers.value('authorization'), isNull);
          ranges.add(req.headers.value('content-range')!);
        } else {
          expect(req.uri.path, contains(':/content'));
        }
        sent.add(body);
        _json(req, <String, Object>{});
      });
      addTearDown(fake.stop);
      final fs = OneDriveFs(({stale}) async => 't', reroute: fake.reroute);
      final f = File(joinPath(tmp.path, 'a.bin'))..writeAsBytesSync(data);
      await fs.upload(f.path, '/');
      expect(sent.takeBytes(), data);
      expect(ranges, ['bytes 0-10485759/10485770', 'bytes 10485760-10485769/10485770']);
      for (final small in [
        <int>[],
        [1, 2],
      ]) {
        f.writeAsBytesSync(small);
        await fs.upload(f.path, '/');
        expect(sent.takeBytes(), small);
      }
      await fs.close();
    });

    test('a próxima página só é pedida ao próprio Graph', () async {
      final fake = await _Fake.start(
        (req, _) async => _json(req, {
          'value': [
            {'name': 'a.txt', 'file': <String, Object>{}, 'size': 1},
          ],
          '@odata.nextLink': 'https://outro.exemplo/pagina2',
        }),
      );
      addTearDown(fake.stop);
      final fs = OneDriveFs(({stale}) async => 't', reroute: fake.reroute);
      expect((await fs.list('/')).single.name, 'a.txt');
      expect(fake.asked.length, 1);
      await fs.close();
    });
  });

  group('login', () {
    late _Fake fake;
    final forms = <Map<String, String>>[];
    var answer = <String, Object?>{};
    late CloudApp app;
    setUp(() async {
      forms.clear();
      fake = await _Fake.start((req, body) async {
        forms.add(Uri.splitQueryString(utf8.decode(body)));
        if (answer['error'] != null) req.response.statusCode = 400;
        _json(req, answer);
      });
      app = CloudApp(
        name: 'Teste',
        key: 'chave',
        authorize: 'https://entrar.exemplo/oauth',
        token: '${fake.reroute(Uri.parse('https://x.y/token'))}',
        scopes: 'ler',
      );
    });
    tearDown(() => fake.stop());

    /// Faz o papel do navegador: volta ao endereço pedido com [reply].
    Future<int> back(String url, Map<String, String> reply, {String? state}) async {
      final q = Uri.parse(url).queryParameters, client = HttpClient();
      try {
        final to = Uri.parse(q['redirect_uri']!)
            .replace(host: '127.0.0.1', queryParameters: {...reply, 'state': state ?? q['state']!});
        final res = await (await client.getUrl(to)).close();
        await res.drain<void>();
        return res.statusCode;
      } finally {
        client.close(force: true);
      }
    }

    test('entra, e ignora quem não sabe o segredo do pedido', () async {
      answer = {'access_token': 'a', 'refresh_token': 'r1'};
      final credential = await cloudSignIn(
        app,
        open: (url) async {
          expect(Uri.parse(url).queryParameters['redirect_uri'], startsWith('http://localhost:'));
          expect(await back(url, {'code': 'falso'}, state: 'outro'), 404);
          expect(await back(url, {'code': 'certo'}), 200);
        },
      );
      expect(credential, 'r1');
      expect(forms.single['code'], 'certo');
      expect(forms.single['code_verifier']!.length, greaterThanOrEqualTo(43));
      expect(forms.single.containsKey('client_secret'), isFalse);
    });

    test('cancelar no navegador avisa', () async {
      await expectLater(
        cloudSignIn(app, open: (url) async => back(url, {'error': 'access_denied'})),
        throwsA(isA<CloudAuthException>()),
      );
    });

    test('guarda a credencial trocada, divide a renovação e reconhece acesso retirado', () async {
      answer = {'access_token': 'a1', 'refresh_token': 'r2', 'expires_in': 3600};
      final saved = <String>[];
      final tokens = cloudTokens(app, 'r1', onRotate: (c) async => saved.add(c));
      expect(await Future.wait([tokens(), tokens()]), ['a1', 'a1']);
      expect((forms.length, forms.single['refresh_token'], saved.single), (1, 'r1', 'r2'));
      await tokens(stale: 'a1');
      expect(forms.last['refresh_token'], 'r2');
      answer = {'error': 'invalid_grant'};
      await expectLater(
        tokens(stale: 'a1'),
        throwsA(isA<CloudAuthException>().having((e) => e.revoked, 'revoked', isTrue)),
      );
    });

    test('sem a chave, o serviço não é oferecido', () {
      expect(const CloudApp(name: 'x', key: '', authorize: '', token: '', scopes: '').available, isFalse);
    });
  });
}
