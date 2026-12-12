import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/network/transfer_history.dart';
import 'package:nexa_files/network/wifi_server.dart';

TransferRecord rec(int i, {bool sent = true}) => TransferRecord(
  sent: sent,
  peer: 'Aparelho $i',
  count: i,
  bytes: i * 1000,
  at: DateTime.fromMillisecondsSinceEpoch(1700000000000 + i),
  folder: '/storage/emulated/0/Download/Nexa Recebidos',
);

void main() {
  test('histórico: ida e volta em JSON, mais recente primeiro e limitado', () {
    var list = <TransferRecord>[];
    for (var i = 0; i < 205; i++) {
      list = addRecord(list, rec(i, sent: i.isEven));
    }
    expect(list.length, 200);
    expect(list.first.peer, 'Aparelho 204');
    final back = decodeHistory(encodeHistory(list));
    expect(back.length, 200);
    expect(back.first.sent, isTrue);
    expect(back[1].sent, isFalse);
    expect(back.first.bytes, 204000);
    expect(back.first.at, list.first.at);
    expect(back.first.folder, list.first.folder);
  });

  test('histórico: arquivo danificado ou registro incompleto não quebra', () {
    expect(decodeHistory('não é json'), isEmpty);
    expect(decodeHistory('{"a":1}'), isEmpty);
    final mixed = '[{"sent":true}, ${encodeHistory([rec(1)]).substring(1)}';
    expect(decodeHistory(mixed).single.peer, 'Aparelho 1');
  });

  test('Compartilhar o Nexa: servidor só entrega o APK', () async {
    final dir = await Directory.systemTemp.createTemp('apk_share');
    final apk = File('${dir.path}/base.apk')..writeAsBytesSync([1, 2, 3, 4]);
    final s = WifiServer('', apk: apk.path);
    const port = 18931;
    await s.start(port: port);
    final client = HttpClient();
    try {
      Future<HttpClientResponse> get(String path) async =>
          (await client.getUrl(Uri.parse('http://127.0.0.1:$port/${s.token}/$path'))).close();
      final ok = await get(WifiServer.apkName);
      expect(ok.statusCode, 200);
      expect(await ok.fold<List<int>>([], (a, b) => a..addAll(b)), [1, 2, 3, 4]);
      for (final p in ['', 'dl?p=base.apk', 'dl?p=../etc']) {
        final r = await get(p);
        await r.drain<void>();
        expect(r.statusCode, 404, reason: p);
      }
    } finally {
      client.close(force: true);
      await s.stop();
      await dir.delete(recursive: true);
    }
  });
}
