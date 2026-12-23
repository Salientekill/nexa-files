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

  Future<void> scenario(Future<RemoteFs> Function() connect, String base, {bool resumes = true}) async {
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

    // Metade já no disco: o resultado tem de ser o arquivo inteiro, sem bytes repetidos nem faltando.
    final viagem = (await fs.list(remote.path)).firstWhere((e) => e.isDir);
    final half = big.length ~/ 2;
    write('metade/grande.bin', Uint8List.sublistView(big, 0, half));
    final steps = <int>[];
    await fs.download((await fs.list(viagem.path)).single, p('metade'), onBytes: steps.add, resume: true);
    expect(File(p('metade/grande.bin')).readAsBytesSync(), big);
    if (resumes) expect(steps.reduce((a, b) => a + b), big.length);
    if (resumes) expect(steps.first, greaterThanOrEqualTo(half));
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

  group('retomar download', () {
    final data = Uint8List.fromList(List.generate(1 << 20, (i) => i * 31 & 0xFF));
    final date = DateTime(2026, 12, 1);
    RemoteEntry entry({DateTime? modified}) =>
        RemoteEntry(path: '/v.bin', isDir: false, size: data.length, modified: modified);

    /// Interrompe na metade (conexão morta de vez) e baixa de novo. Devolve os pontos de início pedidos.
    Future<List<int>> cutAndRetry(_CutFs fs, RemoteEntry e) async {
      Directory(p('d')).createSync();
      final first = RemoteTransferTask.download(connect: fs.connect, entries: [e], targetDir: p('d'));
      await first.run();
      expect(first.state, TransferState.failed);
      fs.repair();
      final again = first.retry();
      await again.run();
      expect(again.errors, isEmpty);
      expect((again.state, again.doneBytes), (TransferState.done, data.length));
      expect(File(p('d/v.bin')).readAsBytesSync(), fs.data);
      expect(Directory(p('d')).listSync().map((e) => baseName(e.path)), ['v.bin']); // sem sobras
      return fs.offsets;
    }

    test('continua de onde parou', () async {
      expect(await cutAndRetry(_CutFs(data, date), entry(modified: date)), [0, data.length ~/ 2]);
    });
    test('servidor que ignora o pedido: recomeça inteiro', () async {
      await cutAndRetry(_CutFs(data, date, honorsRange: false), entry(modified: date));
    });
    test('sem data não emenda', () async {
      expect(await cutAndRetry(_CutFs(data, null), entry()), [0, 0]);
    });
    test('arquivo trocado no servidor não é emendado', () async {
      final fs = _CutFs(data, date);
      fs.onRepair = () {
        fs.data = Uint8List.fromList(data.reversed.toList());
        fs.modified = DateTime(2026, 12, 2);
      };
      expect(await cutAndRetry(fs, entry(modified: date)), [0, 0]);
    });
    test('cancelar apaga o parcial', () async {
      Directory(p('d')).createSync();
      final fs = _CutFs(data, date);
      final t = RemoteTransferTask.download(
        connect: fs.connect,
        entries: [entry(modified: date)],
        targetDir: p('d'),
      );
      fs.onHalf = t.cancel;
      await t.run();
      expect(t.state, TransferState.cancelled);
      expect(Directory(p('d')).listSync(), isEmpty);
    });
  });

  /// Byte a byte, sem o comparador do expect, que leva segundos em dezenas de MB.
  bool sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  group('pausar', () {
    final data = Uint8List.fromList(List.generate(1 << 20, (i) => i * 31 & 0xFF));
    final date = DateTime(2026, 12, 1);
    RemoteTransferTask down(_StepFs fs, {String to = 'd', DateTime? modified}) {
      Directory(p(to)).createSync(recursive: true);
      return RemoteTransferTask.download(
        connect: fs.connect,
        entries: [RemoteEntry(path: '/v.bin', isDir: false, size: data.length, modified: modified)],
        targetDir: p(to),
      );
    }

    /// Espera [ok] virar verdade, sem depender do relógio.
    Future<void> until(bool Function() ok) async {
      for (var i = 0; i < 2000 && !ok(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(ok(), isTrue);
    }

    test('baixar: solta a conexão, continua de onde parou e o arquivo sai inteiro', () async {
      final fs = _StepFs(data, date), t = down(fs, modified: date);
      expect(t.canPause, isTrue);
      final run = t.run();
      await until(() => t.doneBytes >= 3 * _StepFs.step);
      t.pause();
      await until(() => !t.pausing && fs.open == 0);
      final stopped = t.doneBytes;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect((t.doneBytes, t.finished), (stopped, false), reason: 'parada de verdade');
      t.resume();
      await run;
      expect((t.state, t.doneBytes), (TransferState.done, data.length));
      expect(t.errors, isEmpty);
      // ignore: invalid_use_of_protected_member
      expect(t.skippedBytes, 0, reason: 'tudo veio nesta tarefa');
      expect(fs.offsets.length, 2);
      expect(fs.offsets.last, greaterThanOrEqualTo(3 * _StepFs.step));
      expect(File(p('d/v.bin')).readAsBytesSync(), data);
      expect(Directory(p('d')).listSync().length, 1);
    });

    test('pausar e continuar várias vezes seguidas não corrompe', () async {
      final fs = _StepFs(data, date), t = down(fs, modified: date);
      final run = t.run();
      for (var i = 1; i <= 6; i++) {
        await until(() => t.doneBytes >= i * _StepFs.step);
        t
          ..pause()
          ..resume();
      }
      await run;
      expect((t.state, t.doneBytes), (TransferState.done, data.length));
      expect(fs.most, 1, reason: 'nunca duas leituras ao mesmo tempo');
      expect(File(p('d/v.bin')).readAsBytesSync(), data);
    });

    test('arquivo sem data recomeça; trocado durante a pausa também', () async {
      for (final (dir, modified) in [('a', null), ('b', date)]) {
        final fs = _StepFs(data, modified), t = down(fs, to: dir, modified: modified);
        final run = t.run();
        await until(() => t.doneBytes >= 2 * _StepFs.step);
        t.pause();
        await until(() => fs.open == 0 && !t.pausing);
        final other = Uint8List.fromList(data.reversed.toList());
        fs
          ..data = other
          ..modified = modified == null ? null : DateTime(2026, 12, 2);
        t.resume();
        await run;
        expect((t.state, fs.offsets.last), (TransferState.done, 0));
        expect(File(p('$dir/v.bin')).readAsBytesSync(), other);
      }
    });

    test('cancelar pausada para e não deixa sobra; sem rede ao continuar, dá para tentar de novo', () async {
      final fs = _StepFs(data, date), t = down(fs, modified: date);
      final run = t.run();
      await until(() => t.doneBytes >= 2 * _StepFs.step);
      t.pause();
      await until(() => !t.pausing);
      t.cancel();
      await run;
      expect(t.state, TransferState.cancelled);
      expect(Directory(p('d')).listSync(), isEmpty);

      final u = down(fs, to: 'e', modified: date), again = u.run();
      await until(() => u.doneBytes >= 2 * _StepFs.step);
      u.pause();
      await until(() => !u.pausing);
      fs.offline = true;
      u.resume();
      await again;
      expect((u.state, u.canRetry), (TransferState.failed, true));
      fs.offline = false;
      final r = u.retry();
      await r.run();
      expect(r.state, TransferState.done);
      expect(File(p('e/v.bin')).readAsBytesSync(), data);
    });

    test('pausada devolve a vaga para a próxima da fila', () async {
      final fs = [for (var i = 0; i < 3; i++) _StepFs(data, date)];
      final t = [for (var i = 0; i < 3; i++) down(fs[i], to: 'f$i', modified: date)];
      final runs = [for (final x in t) x.run()];
      await until(() => t[0].doneBytes > 0 && t[1].doneBytes > 0);
      expect(t[2].doneBytes, 0, reason: 'no máximo duas por vez');
      t[0].pause();
      t[1].pause();
      await runs[2];
      expect(t[2].state, TransferState.done);
      t[0].resume();
      t[1].resume();
      await Future.wait(runs);
      expect([for (final x in t) x.state], everyElement(TransferState.done));
    });

    test('baixar pelo FTP: continua do meio, e do começo se o servidor não souber', () async {
      Directory(p('srv')).createSync();
      final big = Uint8List.fromList(List.generate(40 << 20, (i) => i * 11 & 0xFF));
      final server = FtpServer(p('srv'));
      await server.start(host: '127.0.0.1');
      try {
        final fs = await RemoteFs.connect(
          RemoteServer(kind: RemoteKind.ftp, host: '127.0.0.1', port: server.port, user: FtpServer.user),
          server.password,
          checkHostKey: (_) => true,
        );
        write('srv/v.bin', big);
        final e = (await fs.list('/')).single;
        for (final (dir, size) in [('meio', big.length ~/ 3), ('quase', big.length - 1), ('maior', big.length + 9)]) {
          write('$dir/v.bin', Uint8List(size)..setRange(0, size.clamp(0, big.length), big));
          final got = <int>[];
          await fs.download(e, p(dir), onBytes: got.add, resume: true);
          expect(sameBytes(File(p('$dir/v.bin')).readAsBytesSync(), big), isTrue, reason: dir);
          expect(got.reduce((a, b) => a + b), big.length);
          if (size < big.length) expect(got.first, size, reason: 'continuou');
        }
        await fs.close();
      } finally {
        await server.stop();
      }
    });

    test('enviar pelo FTP: pausa sem deixar pedaço no servidor e termina inteiro', () async {
      Directory(p('srv')).createSync();
      final server = FtpServer(p('srv'));
      await server.start(host: '127.0.0.1');
      try {
        final big = Uint8List.fromList(List.generate(60 << 20, (i) => i * 7 & 0xFF));
        final t = RemoteTransferTask.upload(
          connect: () => RemoteFs.connect(
            RemoteServer(kind: RemoteKind.ftp, host: '127.0.0.1', port: server.port, user: FtpServer.user),
            server.password,
            checkHostKey: (_) => true,
          ),
          sources: [write('grande.bin', big).path],
          targetDir: '/',
        );
        var once = false;
        t.addListener(() {
          if (once || t.doneBytes == 0) return;
          once = true;
          t.pause();
        });
        final run = t.run();
        await until(() => once && !t.pausing);
        expect(t.finished, isFalse);
        expect(File(p('srv/grande.bin')).existsSync(), isFalse);
        t.resume();
        await run;
        expect(t.errors, isEmpty);
        expect(t.state, TransferState.done);
        expect(sameBytes(File(p('srv/grande.bin')).readAsBytesSync(), big), isTrue);
        expect(Directory(p('srv')).listSync().where((e) => e.path.contains(partSuffix)), isEmpty);
      } finally {
        await server.stop();
      }
    });
  });

  test('conexão que cai guarda até o último pedaço que chegou', () async {
    Directory(p('d')).createSync();
    Stream<List<int>> cut() async* {
      for (var i = 0; i < 30; i++) {
        yield List.filled(1000, i);
      }
      throw const SocketException('caiu');
    }

    var seen = 0;
    await expectLater(
      saveRemote(
        const RemoteEntry(path: '/x.bin', isDir: false, size: 99999),
        p('d'),
        resume: true,
        onBytes: (n) => seen += n,
        open: (_) async => (cut(), 0),
      ),
      throwsA(isA<SocketException>()),
    );
    expect((File(p('d/x.bin')).lengthSync(), seen), (30000, 30000));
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
        resumes: false,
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

/// Servidor com um arquivo só, que manda aos poucos.
class _StepFs implements RemoteFs {
  _StepFs(this.data, this.modified);
  static const step = 1 << 15;
  Uint8List data;
  DateTime? modified;
  bool offline = false;
  final offsets = <int>[];
  int open = 0, reading = 0, most = 0;

  Future<RemoteFs> connect() async {
    if (offline) throw const SocketException('sem rede');
    open++;
    return this;
  }

  @override
  Future<List<RemoteEntry>> list(String path) async => [
    RemoteEntry(path: '/v.bin', isDir: false, size: data.length, modified: modified),
  ];

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) => saveRemote(
    entry,
    localDir,
    resume: resume,
    onBytes: onBytes,
    open: (offset) async {
      offsets.add(offset);
      return (_bytes(offset), offset);
    },
  );

  Stream<List<int>> _bytes(int from) async* {
    most = most > ++reading ? most : reading;
    try {
      for (var i = from; i < data.length; i += step) {
        await Future<void>.delayed(const Duration(milliseconds: 2));
        yield Uint8List.sublistView(data, i, i + step < data.length ? i + step : data.length);
      }
    } finally {
      reading--;
    }
  }

  @override
  Future<void> close() async => open--;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Servidor com um arquivo só, cuja conexão morre na metade até [repair].
class _CutFs implements RemoteFs {
  _CutFs(this.data, this.modified, {this.honorsRange = true});
  Uint8List data;
  DateTime? modified;
  final bool honorsRange;
  final offsets = <int>[];
  void Function()? onRepair, onHalf;
  var _broken = true, _dead = false;

  Future<RemoteFs> connect() async => _dead ? throw const SocketException('caiu') : this;
  void repair() {
    _broken = _dead = false;
    onRepair?.call();
  }

  @override
  Future<List<RemoteEntry>> list(String path) async => _dead
      ? throw const SocketException('caiu')
      : [RemoteEntry(path: '/v.bin', isDir: false, size: data.length, modified: modified)];

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) => saveRemote(
    entry,
    localDir,
    resume: resume,
    onBytes: onBytes,
    open: (offset) async {
      offsets.add(offset);
      return (_bytes(honorsRange ? offset : 0), honorsRange ? offset : 0);
    },
  );

  Stream<List<int>> _bytes(int from) async* {
    yield Uint8List.sublistView(data, from, _broken ? data.length ~/ 2 : data.length);
    if (!_broken) return;
    onHalf?.call();
    _dead = true;
    throw const SocketException('caiu');
  }

  @override
  Future<void> close() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
