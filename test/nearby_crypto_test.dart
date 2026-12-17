import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinenacl/x25519.dart' show SecretBox;
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/network/nearby_crypto.dart';
import 'package:nexa_files/network/nearby_share.dart';

void main() {
  test(
    'cripto do Remetente: mesmo código e chave nos dois lados; blocos fora de ordem ou adulterados falham',
    () async {
      final a = NearbyKeys.generate(), b = NearbyKeys.generate();
      final sa = nearbySession(a.agree(b.public), a.public, b.public);
      final sb = nearbySession(b.agree(a.public), a.public, b.public);
      expect(sa.code, sb.code);
      expect(sa.code, matches(RegExp(r'^\d{3} \d{3}$')));

      final r0 = sealRecord(sa.box, 1, 0, utf8.encode('ola ')), r1 = sealRecord(sa.box, 1, 1, utf8.encode('mundo'));
      // Pedaços de rede que não respeitam a borda dos blocos.
      final joined = [...r0, ...r1];
      final split = [joined.sublist(0, 3), joined.sublist(3, 50), joined.sublist(50)];
      expect(
        utf8.decode((await openRecords(Stream.fromIterable(split), sb.box, 1).toList()).expand((c) => c).toList()),
        'ola mundo',
      );

      // Ordem trocada, outro arquivo (domínio), bloco cortado, byte alterado.
      expect(openRecords(Stream.fromIterable([r1, r0]), sb.box, 1).toList(), throwsFormatException);
      expect(openRecords(Stream.value(r0), sb.box, 2).toList(), throwsFormatException);
      expect(openRecords(Stream.value(r0.sublist(0, r0.length - 1)), sb.box, 1).toList(), throwsFormatException);
      final bad = [...r0]..[r0.length - 1] ^= 1;
      expect(openRecords(Stream.value(bad), sb.box, 1).toList(), throwsFormatException);

      // Chave de ordem baixa (zero) daria segredo previsível.
      expect(() => a.agree(List.filled(32, 0)), throwsFormatException);
    },
  );

  test('remetente: protocolo antigo, compromisso falso e outro endereço são recusados', () async {
    final dst = await Directory.systemTemp.createTemp('nexa_recv_v2');
    addTearDown(() => dst.delete(recursive: true));
    final inbox = joinPath(dst.path, 'in');
    var doneCalls = 0;
    final receiver = NearbyReceiver(name: 'Teste', saveDir: inbox, accept: (_) async => true)
      ..onDone = (_, _) => doneCalls++;
    await receiver.start(udpPort: 45998);
    addTearDown(receiver.stop);
    final port = receiver.port!;

    // HTTP cru para escolher o endereço de origem (127.0.0.1 x 127.0.0.2, ambos loopback no Linux).
    Future<(int, String)> raw(String from, String method, String path, List<int> body) async {
      final s = await Socket.connect(InternetAddress.loopbackIPv4, port, sourceAddress: InternetAddress(from));
      s.add(
        utf8.encode('$method $path HTTP/1.1\r\nHost: x\r\nContent-Length: ${body.length}\r\nConnection: close\r\n\r\n'),
      );
      s.add(body);
      await s.flush();
      final resp = utf8.decode(await s.expand((c) => c).toList(), allowMalformed: true);
      s.destroy();
      final code = int.parse(resp.split(' ')[1]);
      return (code, RegExp(r'\{.*\}').firstMatch(resp)?.group(0) ?? ''); // corpo pode vir em chunks
    }

    final offerJson = utf8.encode(
      jsonEncode({
        'sender': 'Eu',
        'files': [
          {'name': 'a.txt', 'size': 2},
        ],
      }),
    );

    // Remetente antigo: oferta em texto puro, sem troca de chaves.
    expect((await raw('127.0.0.1', 'POST', '/offer', offerJson)).$1, HttpStatus.upgradeRequired);

    Future<(String, NearbyKeys, SecretBox)> hello(String from, {NearbyKeys? lie}) async {
      final keys = NearbyKeys.generate();
      final (code, body) = await raw(
        from,
        'POST',
        '/hello',
        utf8.encode(jsonEncode({'v': nearbyProtocol, 'commit': base64.encode((lie ?? keys).commitment)})),
      );
      expect(code, 200);
      final j = jsonDecode(body) as Map;
      final theirs = base64.decode(j['pk'] as String);
      final s = nearbySession(keys.agree(theirs), keys.public, theirs);
      return (j['id'] as String, keys, s.box);
    }

    List<int> keyBody(NearbyKeys keys) => utf8.encode(jsonEncode({'pk': base64.encode(keys.public)}));
    List<int> offerBody(SecretBox box) =>
        utf8.encode(jsonEncode({'offer': base64.encode(sealRecord(box, 0, 0, offerJson))}));

    // Compromisso com outra chave: quem está no meio tentando escolher a chave depois.
    final (liarId, liarKeys, _) = await hello('127.0.0.1', lie: NearbyKeys.generate());
    expect((await raw('127.0.0.1', 'POST', '/key?id=$liarId', keyBody(liarKeys))).$1, 400);

    // Uma troca pendente por endereço: a /hello seguinte do mesmo endereço derruba a anterior.
    final (oldId, oldKeys, _) = await hello('127.0.0.1');
    final (otherId, otherKeys, other) = await hello('127.0.0.1');
    expect((await raw('127.0.0.1', 'POST', '/key?id=$oldId', keyBody(oldKeys))).$1, 403);

    // Troca de chaves de um endereço, chave e oferta de outro.
    expect((await raw('127.0.0.2', 'POST', '/key?id=$otherId', keyBody(otherKeys))).$1, 403);
    expect((await raw('127.0.0.2', 'POST', '/offer?id=$otherId', offerBody(other))).$1, 403);
    // Oferta sem a chave revelada antes: recusada.
    expect((await raw('127.0.0.1', 'POST', '/offer?id=$otherId', offerBody(other))).$1, 403);

    final (id, keys, s) = await hello('127.0.0.1');
    expect((await raw('127.0.0.1', 'POST', '/key?id=$id', keyBody(keys))).$1, 200);
    expect((await raw('127.0.0.1', 'POST', '/offer?id=$id', offerBody(s))).$1, 200);
    // A mesma troca de chaves não vale para uma segunda oferta.
    expect((await raw('127.0.0.1', 'POST', '/offer?id=$id', offerBody(s))).$1, 403);

    final file = sealRecord(s, 1, 0, utf8.encode('ok'));
    final done = sealRecord(s, 0, 1, utf8.encode('done'));
    // Outro aparelho com o id copiado: recusado, e o arquivo continua pendente para o remetente certo.
    expect((await raw('127.0.0.2', 'PUT', '/file?id=$id&i=0', file)).$1, 403);
    expect((await raw('127.0.0.2', 'POST', '/done?id=$id', done)).$1, 403);
    // Do endereço certo, mas sem a chave (texto puro): não grava.
    expect((await raw('127.0.0.1', 'PUT', '/file?id=$id&i=0', utf8.encode('xx'))).$1, 400);
    expect(File(joinPath(inbox, 'a.txt')).existsSync(), isFalse);
    expect(doneCalls, 0);
  }, skip: Platform.isMacOS ? 'macOS não tem 127.0.0.2 no loopback por padrão' : false);
}
