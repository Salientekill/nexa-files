// Transferências remotas de ponta a ponta contra o servidor FTP do próprio app (e, com NEXA_SFTP_HOST /
// NEXA_WEBDAV_URL definidos, contra servidores de verdade).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/transfer.dart';
import 'package:nexa_files/network/ftp_server.dart';
import 'package:nexa_files/network/isolate_fs.dart';
import 'package:nexa_files/network/remote_fs.dart';
import 'package:nexa_files/network/remote_transfer.dart';
import 'package:nexa_files/network/sftp_webdav.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('rt_'));
  tearDown(() => tmp.deleteSync(recursive: true));
  String p(String rel) => rel.split('/').fold(tmp.path, joinPath);
  File write(String rel, List<int> bytes) => File(p(rel))
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);

  Future<void> scenario(Future<RemoteFs> Function() connect, String base) async {
    final big = Uint8List.fromList(List.generate(3 << 20, (i) => i * 7 & 0xFF));
    write('local/Fotos/viagem/grande.bin', big);
    write('local/Fotos/nota.txt', 'olá'.codeUnits);

    // Envia a pasta inteira.
    final up = RemoteTransferTask.upload(connect: connect, sources: [p('local/Fotos')], targetDir: base);
    await up.run();
    expect(up.errors, isEmpty);
    expect(up.state, TransferState.done);
    expect(up.doneBytes, up.totalBytes);
    final fs = await connect();
    final remote = (await fs.list(base)).singleWhere((e) => e.name == 'Fotos');
    final inside = await fs.list(remote.path);
    expect(inside.map((e) => e.name).toSet(), {'viagem', 'nota.txt'}); // sem .nexa-part
    expect((await fs.list(inside.firstWhere((e) => e.isDir).path)).single.size, big.length);

    // Baixa a pasta inteira.
    Directory(p('baixados')).createSync();
    final down = RemoteTransferTask.download(connect: connect, entries: [remote], targetDir: p('baixados'));
    await down.run();
    expect(down.errors, isEmpty);
    expect(down.state, TransferState.done);
    expect(File(p('baixados/Fotos/viagem/grande.bin')).readAsBytesSync(), big);
    expect(Directory(p('baixados')).listSync().length, 1); // a pasta temporária sumiu

    // Pular e substituir no envio.
    write('local/Fotos/nota.txt', 'versão nova'.codeUnits);
    final skip = RemoteTransferTask.upload(
      connect: connect,
      sources: [p('local/Fotos')],
      targetDir: base,
      policy: ConflictPolicy.skip,
    );
    await skip.run();
    expect(skip.state, TransferState.done);
    int size(List<RemoteEntry> l) => l.firstWhere((e) => e.name == 'nota.txt').size;
    expect(size(await fs.list(remote.path)), 3);
    final over = RemoteTransferTask.upload(
      connect: connect,
      sources: [p('local/Fotos/nota.txt')],
      targetDir: remote.path,
      policy: ConflictPolicy.overwrite,
    );
    await over.run();
    expect(over.errors, isEmpty);
    expect(over.state, TransferState.done);
    expect(size(await fs.list(remote.path)), 11);

    // Manter os dois.
    final both = RemoteTransferTask.upload(
      connect: connect,
      sources: [p('local/Fotos/nota.txt')],
      targetDir: remote.path,
    );
    await both.run();
    expect((await fs.list(remote.path)).map((e) => e.name), contains('nota (1).txt'));

    // Cancelar no meio não deixa nada de nenhum dos lados.
    final huge = write('local/enorme.bin', Uint8List(200 << 20));
    final stopUp = RemoteTransferTask.upload(connect: connect, sources: [huge.path], targetDir: remote.path);
    stopUp.addListener(() => stopUp.doneBytes > 0 ? stopUp.cancel() : null);
    await stopUp.run();
    expect(stopUp.state, TransferState.cancelled);
    expect((await fs.list(remote.path)).where((e) => e.name.contains('enorme')), isEmpty);

    await fs.upload(huge.path, remote.path);
    final remoteHuge = (await fs.list(remote.path)).singleWhere((e) => e.name == 'enorme.bin');
    Directory(p('cancel')).createSync();
    final stopDown = RemoteTransferTask.download(connect: connect, entries: [remoteHuge], targetDir: p('cancel'));
    stopDown.addListener(() => stopDown.doneBytes > 0 ? stopDown.cancel() : null);
    await stopDown.run();
    expect(stopDown.state, TransferState.cancelled);
    expect(Directory(p('cancel')).listSync(), isEmpty);
    await fs.close();
  }

  group('FTP (servidor do próprio app)', () {
    late FtpServer server;
    late Future<RemoteFs> Function() connect;
    setUp(() async {
      Directory(p('srv')).createSync();
      server = FtpServer(p('srv'));
      await server.start(host: '127.0.0.1');
      connect = () => RemoteFs.connect(
        RemoteServer(kind: RemoteKind.ftp, host: '127.0.0.1', port: server.port, user: FtpServer.user),
        server.password,
        checkHostKey: (_) => true,
      );
    });
    tearDown(() => server.stop());

    test('pasta inteira, conflitos e cancelamento', () => scenario(connect, '/'), timeout: const Timeout.factor(4));

    test('excluir numa pasta que sumiu não apaga o arquivo de mesmo nome de outra', () async {
      write('srv/a/foto.jpg', [1]);
      write('srv/b/foto.jpg', [2]);
      final fs = await connect();
      final gone = (await fs.list('/b')).single;
      await fs.list('/a'); // a pasta atual do servidor passa a ser /a
      Directory(p('srv/b')).deleteSync(recursive: true);
      await expectLater(fs.delete(gone), throwsA(isA<FileSystemException>()));
      expect(File(p('srv/a/foto.jpg')).existsSync(), isTrue);
      await fs.close();
    });

    test('arquivo que falha não para os outros e pode ser tentado de novo', () async {
      write('srv/ok.txt', [1]);
      write('srv/depois.txt', [2, 2]);
      final ok = const RemoteEntry(path: '/ok.txt', isDir: false, size: 1);
      final missing = const RemoteEntry(path: '/some.txt', isDir: false, size: 2);
      Directory(p('d')).createSync();
      final t = RemoteTransferTask.download(connect: connect, entries: [missing, ok], targetDir: p('d'));
      await t.run();
      expect((t.state, t.canRetry), (TransferState.failed, true));
      expect(File(p('d/ok.txt')).existsSync(), isTrue);
      File(p('srv/depois.txt')).renameSync(p('srv/some.txt'));
      final again = t.retry();
      await again.run();
      expect((again.state, again.doneFiles), (TransferState.done, 1));
      expect(File(p('d/some.txt')).lengthSync(), 2);
    });
  });

  group('troca no servidor que não renomeia por cima', () {
    Future<void> put(_MemFs fs) => uploadViaPart(fs, '/', 'a', (part) async => fs.files['/$part'] = 'novo');

    test('substitui e não deixa sobras', () async {
      final fs = _MemFs({'/a': 'antigo'});
      await put(fs);
      expect(fs.files, {'/a': 'novo'});
    });
    test('se a troca falha, o antigo volta', () async {
      final fs = _MemFs({'/a': 'antigo'}, failPart: true);
      await expectLater(put(fs), throwsA(anything));
      expect(fs.files['/a'], 'antigo');
    });
    test('pasta de mesmo nome não é apagada', () async {
      final fs = _MemFs({'/a': null});
      await expectLater(put(fs), throwsA(isA<FileSystemException>()));
      expect(fs.files, {'/a': null});
    });
  });

  test('nome do servidor não escapa da pasta local', () {
    for (final n in ['..', '.', '', 'a/b', r'a\b', 'C:x']) {
      expect(isSafeRemoteName(n), isFalse, reason: n);
    }
    expect(isSafeRemoteName('foto (1).jpg'), isTrue);
  });

  final sftp = Platform.environment['NEXA_SFTP_HOST'];
  test('SFTP', () async {
    await scenario(
      () => SftpFs.connect(
        host: sftp!,
        port: int.parse(Platform.environment['NEXA_SFTP_PORT']!),
        user: 'teste',
        password: 'segredo',
        checkHostKey: (_) => true,
      ),
      '/',
    );
  }, skip: sftp == null ? 'defina NEXA_SFTP_HOST/NEXA_SFTP_PORT' : false);

  test('SFTP em outro isolate (como o app usa)', () async {
    final server = RemoteServer(
      kind: RemoteKind.sftp,
      host: sftp!,
      port: int.parse(Platform.environment['NEXA_SFTP_PORT']!),
      user: 'teste',
    );
    String? key;
    final fs = await RemoteFs.connect(server, 'segredo', checkHostKey: (fp) => (key = fp).isNotEmpty);
    for (final e in await fs.list('/')) {
      await fs.delete(e); // sobras do teste anterior
    }
    await fs.close();
    await expectLater(IsolateFs.connect(server, 'segredo', hostKey: 'outra'), throwsA(isA<RemoteFailure>()));
    await scenario(() => IsolateFs.connect(server, 'segredo', hostKey: key), '/');
  }, skip: sftp == null ? 'defina NEXA_SFTP_HOST/NEXA_SFTP_PORT' : false);

  final ftps = Platform.environment['NEXA_FTPS_PORT'];
  test(
    'FTPS (TLS explícito)',
    () async {
      await scenario(
        () => RemoteFs.connect(
          RemoteServer(
            kind: RemoteKind.ftp,
            host: '127.0.0.1',
            port: int.parse(ftps!),
            user: 'teste',
            ftpSecurity: 'ftpes',
          ),
          'segredo',
          checkHostKey: (_) => true,
        ),
        '/',
      );
    },
    skip: ftps == null ? 'defina NEXA_FTPS_PORT' : false,
    timeout: const Timeout.factor(4),
  );

  final dav = Platform.environment['NEXA_WEBDAV_URL'];
  test(
    'WebDAV',
    () => scenario(() async => WebDavFs(dav!, 'teste', 'segredo123'), '/'),
    skip: dav == null ? 'defina NEXA_WEBDAV_URL' : false,
  );
}

/// Servidor em memória; valor null = pasta.
class _MemFs implements RemoteFs {
  _MemFs(this.files, {this.failPart = false});
  final Map<String, String?> files;
  final bool failPart;

  @override
  Future<List<RemoteEntry>> list(String path) async => [
    for (final f in files.entries) RemoteEntry(path: f.key, isDir: f.value == null),
  ];
  @override
  Future<void> delete(RemoteEntry entry) async {
    if (!files.containsKey(entry.path)) throw const FileSystemException('não existe');
    files.remove(entry.path);
  }

  @override
  Future<void> rename(RemoteEntry entry, String newName) async {
    if (files.containsKey('/$newName') || (failPart && entry.name == 'a$partSuffix')) {
      throw const FileSystemException('recusado');
    }
    files['/$newName'] = files.remove(entry.path);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
