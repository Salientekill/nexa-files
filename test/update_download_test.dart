import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/update_check.dart';

// O download do APK é a única coisa que o app instala por conta própria: a conferência do SHA-256 e a limpeza do
// que não bateu precisam continuar funcionando.
void main() {
  late Directory dir;
  late HttpServer server;
  late Map<String, List<int>> files; // caminho -> corpo servido
  var requests = 0;

  final apk = utf8.encode('apk de verdade ' * 1000);
  final apkSum = sha256.convert(apk).toString();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nexa_update');
    requests = 0;
    files = {
      '/NexaFiles-arm64.apk': apk,
      '/SHA256SUMS.txt': utf8.encode('$apkSum  NexaFiles-arm64.apk\n${'0' * 64}  NexaFiles-arm32.apk\n'),
    };
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((req) async {
      requests++;
      final body = files[req.uri.path];
      if (body == null) {
        req.response.statusCode = HttpStatus.notFound;
      } else {
        req.response.add(body);
      }
      await req.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  Uri url(String path) => Uri.parse('http://127.0.0.1:${server.port}$path');
  File target([String name = 'NexaFiles-arm64.apk']) => File('${dir.path}/$name');

  ReleaseInfo release({bool sums = true}) => ReleaseInfo(
    version: '9.9.9',
    notes: '',
    page: url('/'),
    assets: [
      ReleaseAsset('NexaFiles-arm64.apk', url('/NexaFiles-arm64.apk'), apk.length),
      ReleaseAsset('NexaFiles-arm32.apk', url('/NexaFiles-arm64.apk'), apk.length), // soma publicada não bate
      ReleaseAsset('NexaFiles-x86_64.apk', url('/NexaFiles-arm64.apk'), apk.length), // fora do SHA256SUMS
      if (sums) ReleaseAsset('SHA256SUMS.txt', url('/SHA256SUMS.txt'), 0),
    ],
  );

  test('baixa e confere contra o SHA256SUMS da release', () async {
    final r = release();
    final f = await downloadVerified(r, r.asset('NexaFiles-arm64.apk')!, dir.path);
    expect(await f.readAsBytes(), apk);
  });

  test('soma que não bate: lança e apaga o que baixou', () async {
    final r = release();
    await expectLater(
      downloadVerified(r, r.asset('NexaFiles-arm32.apk')!, dir.path),
      throwsA(isA<FileSystemException>()),
    );
    expect(target('NexaFiles-arm32.apk').existsSync(), isFalse);
  });

  test('sem SHA256SUMS ou sem linha para o arquivo: não baixa nada', () async {
    final semSums = release(sums: false);
    await expectLater(
      downloadVerified(semSums, semSums.asset('NexaFiles-arm64.apk')!, dir.path),
      throwsA(isA<FileSystemException>()),
    );
    expect(requests, 0);

    final r = release();
    await expectLater(
      downloadVerified(r, r.asset('NexaFiles-x86_64.apk')!, dir.path),
      throwsA(isA<FileSystemException>()),
    );
    expect(requests, 1); // só o SHA256SUMS
    expect(target('NexaFiles-x86_64.apk').existsSync(), isFalse);
  });

  test('servidor mandando mais do que o tamanho anunciado é cortado', () async {
    files['/NexaFiles-arm64.apk'] = [...apk, ...List.filled(5000, 0)];
    await expectLater(
      downloadChecked(url('/NexaFiles-arm64.apk'), apkSum, target(), size: apk.length),
      throwsA(isA<FileSystemException>()),
    );
    expect(target().existsSync(), isFalse);
  });

  test('cancelar no meio apaga o parcial', () async {
    await expectLater(
      downloadChecked(url('/NexaFiles-arm64.apk'), apkSum, target(), cancelled: () => true),
      throwsA(isA<FileSystemException>()),
    );
    expect(target().existsSync(), isFalse);
  });

  test('resposta diferente de 200 é erro, sem arquivo', () async {
    await expectLater(downloadChecked(url('/sumiu.apk'), apkSum, target()), throwsA(isA<HttpException>()));
    expect(target().existsSync(), isFalse);
  });

  test('já baixado e conferido: reaproveita sem rede; adulterado: baixa de novo', () async {
    await target().writeAsBytes(apk);
    await downloadChecked(url('/NexaFiles-arm64.apk'), apkSum, target());
    expect(requests, 0);

    await target().writeAsString('trocado por outro');
    final f = await downloadChecked(url('/NexaFiles-arm64.apk'), apkSum, target());
    expect(requests, 1);
    expect(await f.readAsBytes(), apk);
  });

  test('progresso chega ao total (servidor sem Content-Length usa o tamanho da release)', () async {
    var last = (0, 0);
    await downloadChecked(
      url('/NexaFiles-arm64.apk'),
      apkSum,
      target(),
      size: apk.length,
      onProgress: (r, t) => last = (r, t),
    );
    expect(last, (apk.length, apk.length));
  });
}
