import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/network/spake2.dart';
import 'package:nexa_files/network/wormhole.dart';

String _hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

/// Servidor de apresentação mínimo, para testar sem internet.
Future<HttpServer> _mailbox() async {
  final http = await HttpServer.bind('127.0.0.1', 0);
  final messages = <String, List<Map<String, Object?>>>{};
  final open = <String, List<WebSocket>>{};
  http.transform(WebSocketTransformer()).listen((ws) {
    String? side, box;
    void say(Map<String, Object?> m, [WebSocket? to]) => (to ?? ws).add(jsonEncode(m));
    say({'type': 'welcome', 'welcome': <String, Object?>{}});
    ws.listen((data) {
      final m = jsonDecode(data as String) as Map<String, dynamic>;
      switch (m['type']) {
        case 'bind':
          side = m['side'] as String;
        case 'allocate':
          say({'type': 'allocated', 'nameplate': '7'});
        case 'claim':
          say({'type': 'claimed', 'mailbox': 'm${m['nameplate']}'});
        case 'open':
          box = m['mailbox'] as String;
          (open[box!] ??= []).add(ws);
          (messages[box!] ??= []).forEach(say);
        case 'add':
          final out = {'type': 'message', 'side': side, 'phase': m['phase'], 'body': m['body']};
          messages[box!]!.add(out);
          for (final w in open[box!]!) {
            say(out, w);
          }
        case 'close':
          say({'type': 'closed'});
      }
    });
  });
  return http;
}

void main() {
  test('SPAKE2: mesmos valores do cliente oficial (python-spake2)', () {
    final a = Spake2('4-123-456', 'app', secret: BigInt.parse('12345678901234567890'));
    final b = Spake2('4-123-456', 'app', secret: BigInt.from(987654321));
    expect(_hex(a.message), '53578acba0fc08281215aef12237252b6c4d36cde4bc040db9d553d74c0142b843');
    expect(_hex(b.message), '5360eb33f5b4dc96fcb8623ff9369295bdbc8f7622fd6f2f08cd6d101c2e004792');
    const key = '2afc30d0fe6d0998694747aa6d512b2bd54aaa576a72691da0ab26996a813134';
    expect(_hex(a.finish(b.message)), key);
    expect(_hex(b.finish(a.message)), key);
  });

  test('SPAKE2: código diferente dá chave diferente; ponto inválido e reflexo são recusados', () {
    final a = Spake2('4-123-456', 'app'), b = Spake2('4-123-457', 'app');
    expect(a.finish(b.message), isNot(b.finish(a.message)));
    expect(() => a.finish(a.message), throwsFormatException);
    expect(() => a.finish([0x53, 1, ...List.filled(31, 0)]), throwsFormatException); // elemento neutro
    expect(() => a.finish([0x53, ...List.filled(32, 0)]), throwsFormatException); // ordem 4
    expect(() => a.finish([0x41, ...b.message.skip(1)]), throwsFormatException);
  });

  test('código digitado de vários jeitos', () {
    expect(normalizeWormholeCode(' 7 123 456 '), '7-123-456');
    expect(normalizeWormholeCode('7-Guitarra - Azul'), '7-guitarra-azul');
    expect(isWormholeCode('7-123-456'), isTrue);
    for (final bad in ['', '7', '7-', 'abc-123', '123456']) {
      expect(isWormholeCode(normalizeWormholeCode(bad)), isFalse, reason: bad);
    }
  });

  test('oferta que vem de fora é conferida', () {
    final o = WormholeOffer.parse(jsonDecode('{"file":{"filename":"a.txt","filesize":5}}'));
    expect((o.name, o.size, o.isFolder), ('a.txt', 5, false));
    final back = WormholeOffer.parse(
      jsonDecode(jsonEncode(const WormholeOffer('p', 9, isFolder: true, files: 2).toJson())),
    );
    expect((back.name, back.files, back.isFolder), ('p', 2, true));
    for (final bad in ['{"message":"oi"}', '{"file":{"filename":"a","filesize":-1}}', '[]', 'null']) {
      expect(() => WormholeOffer.parse(jsonDecode(bad)), throwsFormatException);
    }
  });

  group('transferência inteira', () {
    late Directory dir;
    late File file;
    late HttpServer mail;
    late ServerSocket deadRelay; // ninguém atende: prova que o caminho direto basta
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('nexa_worm');
      final r = Random(1);
      file = File('${dir.path}/vídeo.mp4')..writeAsBytesSync([for (var i = 0; i < 700000; i++) r.nextInt(256)]);
      mail = await _mailbox();
      deadRelay = await ServerSocket.bind('127.0.0.1', 0);
    });
    tearDown(() async {
      await mail.close(force: true);
      await deadRelay.close();
      await dir.delete(recursive: true);
    });
    Wormhole wormhole() =>
        Wormhole(mailboxUrl: 'ws://127.0.0.1:${mail.port}/v1', relay: (host: '127.0.0.1', port: deadRelay.port));

    test('chega igual, com progresso', () async {
      final code = Completer<String>();
      var last = 0;
      final sending = wormhole().send(
        file.path,
        const WormholeOffer('vídeo.mp4', 700000),
        onCode: code.complete,
        onProgress: (done, _) => last = done,
      );
      final offer = await wormhole().receive(await code.future, accept: (o) async => '${dir.path}/recebido');
      await sending;
      expect(offer.name, 'vídeo.mp4');
      expect(last, 700000);
      expect(File('${dir.path}/recebido').readAsBytesSync(), file.readAsBytesSync());
    });

    Matcher fails(WormholeError e) => throwsA(isA<WormholeException>().having((x) => x.error, 'erro', e));

    test('código errado não recebe nada, e quem envia fica sabendo', () async {
      final code = Completer<String>();
      final sending = wormhole().send(file.path, const WormholeOffer('a', 700000), onCode: code.complete);
      final sent = expectLater(sending, fails(WormholeError.wrongCode));
      await code.future;
      await expectLater(
        wormhole().receive('7-errado', accept: (_) async => fail('não devia oferecer')),
        fails(WormholeError.wrongCode),
      );
      await sent;
    });

    test('recusar e cancelar', () async {
      var code = Completer<String>();
      final refused = expectLater(
        wormhole().send(file.path, const WormholeOffer('a', 700000), onCode: code.complete),
        fails(WormholeError.declined),
      );
      await expectLater(
        wormhole().receive(await code.future, accept: (_) async => null),
        fails(WormholeError.declined),
      );
      await refused;

      code = Completer<String>();
      final w = wormhole();
      final cancelled = expectLater(
        w.send(file.path, const WormholeOffer('a', 700000), onCode: code.complete),
        fails(WormholeError.interrupted),
      );
      await code.future;
      w.cancel();
      await cancelled;
    });

    test('cancelar enquanto procura um caminho para na hora', () async {
      final code = Completer<String>();
      final sender = wormhole();
      final sent = expectLater(
        sender.send(file.path, const WormholeOffer('a', 700000), onCode: code.complete),
        fails(WormholeError.interrupted),
      );
      final receiver = wormhole();
      final clock = Stopwatch();
      await expectLater(
        receiver.receive(
          await code.future,
          accept: (_) async {
            sender.cancel(); // ninguém mais do outro lado
            Timer(const Duration(milliseconds: 300), () {
              clock.start();
              receiver.cancel();
            });
            return '${dir.path}/x';
          },
        ),
        fails(WormholeError.interrupted),
      );
      await sent;
      expect(clock.elapsed, lessThan(const Duration(seconds: 8)));
    });

    test('arquivo incompleto é apagado', () async {
      final code = Completer<String>();
      final sending = expectLater(
        wormhole().send(file.path, const WormholeOffer('a', 900000), onCode: code.complete), // anuncia mais do que tem
        fails(WormholeError.interrupted),
      );
      await expectLater(
        wormhole().receive(await code.future, accept: (_) async => '${dir.path}/parcial'),
        fails(WormholeError.interrupted),
      );
      await sending;
      expect(File('${dir.path}/parcial').existsSync(), isFalse);
    });
  });

  // Contra o programa oficial: NEXA_WORMHOLE = "python|pasta dos pacotes|ws://host:porta/v1|porta do retransmissor".
  final live = Platform.environment['NEXA_WORMHOLE']?.split('|');
  group('programa oficial', skip: live == null ? 'defina NEXA_WORMHOLE' : false, () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('nexa_worm'));
    tearDown(() => dir.delete(recursive: true));
    final relayPort = int.parse(live?[3] ?? '0');
    Wormhole wormhole() => Wormhole(mailboxUrl: live![2], relay: (host: '127.0.0.1', port: relayPort));
    Future<Process> official(List<String> args) async {
      final p = await Process.start(
        live![0],
        [
          '-c',
          'from wormhole.cli.cli import wormhole; wormhole()',
          '--relay-url',
          live[2],
          '--transit-helper',
          'tcp:127.0.0.1:$relayPort',
          ...args,
        ],
        workingDirectory: dir.path,
        environment: {'PYTHONPATH': live[1], 'PYTHONIOENCODING': 'utf-8'},
      );
      // Sem ler a saída, ele para quando o espaço dela enche. Só aparece se o teste falhar.
      for (final out in [p.stdout, p.stderr]) {
        utf8.decoder.bind(out).listen(printOnFailure);
      }
      addTearDown(p.kill);
      return p;
    }

    final data = List.generate(5000000, (i) => (i * 31 + i ~/ 999) & 255);

    for (final direct in [true, false]) {
      final how = direct ? 'direto' : 'pelo retransmissor';
      final flags = direct ? const <String>[] : const ['--no-listen'];
      test('envia para ele, $how', () async {
        final f = File('${dir.path}/origem.bin')..writeAsBytesSync(data);
        late Process p;
        await wormhole().send(
          f.path,
          WormholeOffer('foto ção.bin', data.length),
          onCode: (code) async => p = await official(['receive', ...flags, '--accept-file', code]),
        );
        expect(await p.exitCode, 0);
        expect(File('${dir.path}/foto ção.bin').readAsBytesSync(), data);
      });

      test('recebe dele, $how', () async {
        final code = '${100 + Random().nextInt(900000)}-guitarra-azul'; // o servidor recusa código repetido
        final f = File('${dir.path}/origem.bin')..writeAsBytesSync(data);
        final p = await official(['send', ...flags, '--code', code, f.path]);
        await Future<void>.delayed(const Duration(seconds: 4));
        final o = await wormhole().receive(code, accept: (_) async => '${dir.path}/chegou');
        expect((o.name, o.size), ('origem.bin', data.length));
        expect(File('${dir.path}/chegou').readAsBytesSync(), data);
        expect(await p.exitCode, 0);
      });
    }
  });
}
