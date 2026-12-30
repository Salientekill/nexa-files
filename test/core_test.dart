import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:ui' show Locale;
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/duplicates.dart';
import 'package:nexa_files/core/apps.dart';
import 'package:nexa_files/core/archive_multi.dart' show PackFormat;
import 'package:nexa_files/core/archive_ops.dart';
import 'package:nexa_files/core/audio_filter.dart';
import 'package:nexa_files/core/auto_clean.dart';
import 'package:nexa_files/core/batch_rename.dart';
import 'package:nexa_files/core/checksum.dart';
import 'package:nexa_files/core/docx.dart';
import 'package:nexa_files/core/downloader.dart';
import 'package:nexa_files/core/file_kinds.dart';
import 'package:nexa_files/core/format.dart';
import 'package:nexa_files/core/gif_maker.dart';
import 'package:nexa_files/core/job_builders.dart';
import 'package:nexa_files/core/jobs.dart';
import 'package:nexa_files/core/page_ranges.dart';
import 'package:nexa_files/core/pdf_tools.dart';
import 'package:nexa_files/ui/viewers/video_tracks.dart';
import 'package:nexa_files/core/resume_store.dart';
import 'package:nexa_files/core/storage_index.dart';
import 'package:nexa_files/core/storage_report.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/platform_bridge.dart';
import 'package:nexa_files/core/transfer.dart';
import 'package:nexa_files/core/trash.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/network/drive_fs.dart';
import 'package:nexa_files/network/auto_backup.dart';
import 'package:nexa_files/network/dlna.dart';
import 'package:nexa_files/network/net_util.dart';
import 'package:nexa_files/network/folder_sync.dart';
import 'package:nexa_files/network/media_server.dart';
import 'package:nexa_files/network/lan_scan.dart';
import 'package:nexa_files/network/nearby_share.dart';
import 'package:nexa_files/network/remote_fs.dart';
import 'package:nexa_files/network/s3_fs.dart';
import 'package:nexa_files/network/wifi_server.dart';

void _noReport(int _) {}

void main() {
  test('isolates herdam o idioma do app', () async {
    appLocale = const Locale('en');
    addTearDown(() => appLocale = const Locale('pt'));
    expect(await Job.start((_) => currentL10n.cancel).result, 'Cancel');
    await expectLater(Job.start((_) => parsePageRanges('', 3)).result, throwsA(contains('Enter the pages')));
  });

  test('nomes do Google Drive: sem barra e com a extensão do formato exportado', () {
    expect(driveDisplayName('Relatório', 'application/vnd.google-apps.document'), 'Relatório.docx');
    expect(driveDisplayName('Contas.xlsx', 'application/vnd.google-apps.spreadsheet'), 'Contas.xlsx');
    expect(driveDisplayName('a/b.jpg', 'image/jpeg'), 'a／b.jpg');
  });

  late Directory tmp;
  String p(String rel) => joinPath(tmp.path, rel.replaceAll('/', Platform.pathSeparator));
  void write(String rel, String content) => File(p(rel))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  setUp(() => tmp = Directory.systemTemp.createTempSync('nexa_test_'));
  tearDown(() async {
    // No Windows, um isolate recém-cancelado ainda segura o arquivo por um instante.
    for (var left = 20; ; left--) {
      try {
        return tmp.deleteSync(recursive: true);
      } on FileSystemException {
        if (left == 0) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  });

  group('format', () {
    test('bytes e números no padrão brasileiro', () {
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1536), '1,5 KB');
      expect(formatBytes(5 * 1024 * 1024 * 1024), '5,0 GB');
      expect(formatBytes(150 * 1024 * 1024), '150 MB');
      expect(formatCount(1234567), '1.234.567');
      expect(formatRelativeDate(DateTime(2026, 3, 1, 9, 5), now: DateTime(2026, 3, 1, 20)), 'Hoje 09:05');
    });

    test('categoria por extensão', () {
      expect(FileKind.of('foto.JPG'), FileKind.image);
      expect(FileKind.of('/a/b/app.apk'), FileKind.apk);
      expect(FileKind.of('semextensao'), FileKind.other);
      expect(extensionOf('.oculto'), '');
    });
  });

  group('fs', () {
    test('validação de nomes', () {
      expect(validateName('ok.txt'), isNull);
      expect(validateName(''), isNotNull);
      expect(validateName('a/b'), isNotNull);
      expect(validateName('CON.txt'), isNotNull);
      expect(validateName('fim.'), isNotNull);
    });

    test('caminhos: pai, contido, nome livre', () async {
      expect(isWithin(tmp.path, p('a/b')), isTrue);
      expect(isWithin(p('a'), p('ab/c')), isFalse);
      expect(parentOf(p('a/b')), p('a'));
      write('x.txt', '1');
      expect(baseName(await uniquePath(tmp.path, 'x.txt')), 'x (1).txt');
      expect(baseName(await uniquePath(tmp.path, 'novo.txt')), 'novo.txt');
    });

    test('listar, ordenar e ocultos', () async {
      write('b.txt', '22');
      write('a.txt', '1');
      write('.oculto', '');
      Directory(p('pasta')).createSync();
      final list = sortEntries(await listDirectory(tmp.path), SortBy.name);
      expect(list.map((e) => e.name), ['pasta', 'a.txt', 'b.txt']);
      expect((await listDirectory(tmp.path, showHidden: true)).length, 4);
    });

    test('renomear recusa nome existente', () async {
      write('a.txt', '1');
      write('b.txt', '2');
      expect(() => renameEntry(p('a.txt'), 'b.txt'), throwsA(isA<FileSystemException>()));
      expect(baseName(await renameEntry(p('a.txt'), 'c.txt')), 'c.txt');
    });
  });

  group('transfer', () {
    test('copia pasta recursivamente e mantém os dois em conflito', () async {
      write('src/sub/f.txt', 'conteudo');
      Directory(p('dst/src')).createSync(recursive: true);
      final t = TransferTask(sources: [p('src')], targetDir: p('dst'), move: false);
      await t.run();
      expect(t.state, TransferState.done);
      expect(File(p('dst/src (1)/sub/f.txt')).readAsStringSync(), 'conteudo');
      expect(Directory(p('src')).existsSync(), isTrue);
    });

    test('mover apaga a origem; copiar pasta para dentro dela mesma falha', () async {
      write('src/f.txt', 'x');
      Directory(p('dst')).createSync();
      final move = TransferTask(sources: [p('src')], targetDir: p('dst'), move: true);
      await move.run();
      expect(Directory(p('src')).existsSync(), isFalse);
      expect(File(p('dst/src/f.txt')).existsSync(), isTrue);

      final loop = TransferTask(sources: [p('dst')], targetDir: p('dst/src'), move: false);
      await loop.run();
      expect(loop.state, TransferState.failed);
    });

    test('substituir troca o conteúdo e não deixa temporários', () async {
      write('src/a.txt', 'novo');
      write('dst/a.txt', 'antigo');
      final t = TransferTask(
        sources: [p('src/a.txt')],
        targetDir: p('dst'),
        move: false,
        policy: ConflictPolicy.overwrite,
      );
      await t.run();
      expect(t.state, TransferState.done);
      expect(File(p('dst/a.txt')).readAsStringSync(), 'novo');
      expect(Directory(p('dst')).listSync().map((e) => baseName(e.path)), ['a.txt']);
    });

    test('substituir pasta por pasta junta o conteúdo: o que só existe no destino fica', () async {
      for (final move in [false, true]) {
        write('o$move/F/a.txt', 'novo');
        write('o$move/F/sub/c.txt', 'c');
        write('d$move/F/a.txt', 'antigo');
        write('d$move/F/sub/so-no-destino.txt', 'fica');
        final t = TransferTask(
          sources: [p('o$move/F')],
          targetDir: p('d$move'),
          move: move,
          policy: ConflictPolicy.overwrite,
        );
        await t.run();
        expect(t.state, TransferState.done);
        expect(File(p('d$move/F/a.txt')).readAsStringSync(), 'novo');
        expect(File(p('d$move/F/sub/c.txt')).existsSync(), isTrue);
        expect(File(p('d$move/F/sub/so-no-destino.txt')).readAsStringSync(), 'fica');
        expect(Directory(p('o$move/F')).existsSync(), !move);
      }
    });

    test('substituir pasta por arquivo de mesmo nome guarda os dois', () async {
      Directory(p('D/fotos')).createSync(recursive: true);
      File(p('D/fotos/unica.jpg')).writeAsStringSync('minha');
      Directory(p('O')).createSync();
      File(p('O/fotos')).writeAsStringSync('arquivo');
      for (final move in [false, true]) {
        final t = TransferTask(
          sources: [p('O/fotos')],
          targetDir: p('D'),
          move: move,
          policy: ConflictPolicy.overwrite,
        );
        await t.run();
        expect(t.errors, isEmpty);
      }
      expect(File(p('D/fotos/unica.jpg')).readAsStringSync(), 'minha');
      expect(File(p('D/fotos (1)')).readAsStringSync(), 'arquivo');
      expect(File(p('O/fotos')).existsSync(), isFalse);
    });

    test('substituir nunca apaga um destino que contém a origem', () async {
      write('X/Y/Y/dado.txt', 'importante');
      final t = TransferTask(sources: [p('X/Y/Y')], targetDir: p('X'), move: false, policy: ConflictPolicy.overwrite);
      await t.run();
      expect(File(p('X/Y/Y/dado.txt')).readAsStringSync(), 'importante');
    });
  });

  group('lixeira', () {
    test('mover para a lixeira, listar e restaurar', () async {
      write('docs/nota.txt', 'oi');
      final trash = Trash([StorageVolume(path: tmp.path, label: 't', total: 0, free: 0)], home: tmp.path);
      final item = await trash.moveToTrash(p('docs/nota.txt'));
      expect(File(p('docs/nota.txt')).existsSync(), isFalse);
      expect((await trash.list()).single.originalPath, p('docs/nota.txt'));
      write('docs/nota.txt', 'nova'); // nome ocupado: restaura com sufixo
      final restored = await trash.restore(item);
      expect(baseName(restored), 'nota (1).txt');
      expect(File(restored).readAsStringSync(), 'oi');
      expect(await trash.list(), isEmpty);
    });

    test('apagar de vez some da lista na hora e limpa o disco depois', () async {
      write('pasta/a/1.txt', '1');
      write('pasta/b/2.txt', '2');
      final trash = Trash([StorageVolume(path: tmp.path, label: 't', total: 0, free: 0)], home: tmp.path);
      final item = await trash.moveToTrash(p('pasta'));
      await trash.deleteForever(item);
      expect(await trash.list(), isEmpty);
      await trash.purgeLater();
      expect(Directory(p('$trashFolderName/purge')).listSync(), isEmpty);
      expect(Directory(item.storedPath).existsSync(), isFalse);
    });

    test('purge que virou link não apaga o destino', () async {
      write('fora/foto.jpg', 'x');
      Directory(p(trashFolderName)).createSync(recursive: true);
      try {
        Link(p('$trashFolderName/purge')).createSync(p('fora'));
      } on FileSystemException {
        return; // Windows sem permissão de criar link
      }
      final trash = Trash([StorageVolume(path: tmp.path, label: 't', total: 0, free: 0)], home: tmp.path);
      await trash.purgeLater();
      expect(File(p('fora/foto.jpg')).existsSync(), isTrue);
    });
  });

  group('análise', () {
    test('duplicados, plano de remoção e pastas de projeto', () async {
      final big = 'x' * 100000;
      write('a/1.bin', big);
      write('b/2.bin', big);
      write('c.bin', '${'x' * 99999}y'); // mesmo tamanho, conteúdo diferente
      write('.git/objects/3.bin', big);
      write('s1.txt', 'pequeno');
      write('s2.txt', 'pequeno');
      final dupes = await duplicatesJob(scanIndexSync(tmp.path).sizeGroups(tmp.path).expand((g) => g)).result;
      final groups = <int, Set<String>>{};
      for (final d in dupes) {
        (groups[d.group] ??= {}).add(baseName(d.path));
      }
      expect(
        groups.values,
        containsAll([
          {'1.bin', '2.bin', '3.bin'},
          {'s1.txt', 's2.txt'},
        ]),
      );
      final plan = planDuplicateRemoval(dupes).map((d) => d.path);
      expect(plan.any(isInDevFolder), isFalse);
      expect(plan.length, 2); // uma cópia extra por grupo (a do .git é protegida)
    });

    test('limpeza ignora .nomedia e pastas de projeto', () {
      write('Pictures/.thumbnails/.nomedia', '');
      write('Pictures/.thumbnails/t1.jpg', 'x');
      write('app/debug.log', 'log');
      write('proj/node_modules/x/a.log', 'log');
      write('Android/data/outro.app/files/sessao.tmp', 'dados de outro app');
      final groups = findJunk(tmp.path, const [], _noReport);
      final junk = {for (final g in groups) g.title: g.items.map((i) => baseName(i.path))};
      expect(junk['Miniaturas em cache'], ['t1.jpg']);
      expect(junk['Logs e temporários soltos'], ['debug.log']);
      expect(groups.firstWhere((g) => g.title.startsWith('Logs')).kind.disposable, isFalse);
    });

    test('recentes ignora antigos, ocultos e dados de apps', () {
      write('Documents/novo.txt', 'x');
      write('Documents/velho.txt', 'x');
      File(p('Documents/velho.txt')).setLastModifiedSync(DateTime.now().subtract(const Duration(days: 30)));
      write('.cache/oculto.bin', 'x');
      write('Android/data/app/x.db', 'x');
      expect(scanIndexSync(tmp.path).recent(tmp.path, 7).map((i) => baseName(i.path)), ['novo.txt']);
    });

    test('tipos e pastas', () {
      write('v.mp4', 'v' * 300);
      write('sub/i.jpg', 'i' * 100);
      final idx = scanIndexSync(tmp.path);
      expect(idx.sizeByKind(tmp.path), {FileKind.image: 100, FileKind.video: 300});
      expect(idx.children(tmp.path).firstWhere((i) => i.isDir).count, 1);
    });

    test('treemap preenche a área sem sair dela', () {
      final values = <double>[500, 300, 120, 50, 20, 9, 1];
      final rects = squarify(values, const Rectangle(0, 0, 400, 300));
      expect(rects.length, values.length);
      final area = rects.fold<double>(0, (s, r) => s + r.width * r.height);
      expect(area, closeTo(400 * 300, 1e-6));
      for (final r in rects) {
        expect(r.left >= -1e-9 && r.top >= -1e-9 && r.right <= 400 + 1e-6 && r.bottom <= 300 + 1e-6, isTrue);
      }
      expect(squarify([], const Rectangle(0, 0, 10, 10)), isEmpty);
    });
  });

  test('zip: arquivo corrompido dá erro em vez de lista vazia', () {
    write('ruim.apk', 'isto não é um zip ' * 50);
    expect(() => listZip(p('ruim.apk')), throwsFormatException);
  });

  test('zip: compactar e extrair preservando conteúdo', () {
    write('pasta/a.txt', 'A');
    write('b.txt', 'B');
    final zip = createZip([p('pasta'), p('b.txt')], p('out.zip'), _noReport);
    expect(listZip(zip).where((e) => !e.isDir).map((e) => e.name).toSet(), {'pasta/a.txt', 'b.txt'});
    extractZip(zip, p('ext'));
    expect(File(p('ext/pasta/a.txt')).readAsStringSync(), 'A');
  });

  test('extração para ao passar do limite (arquivo-bomba) e não deixa a pasta pela metade', () async {
    write('grande.txt', 'x' * 100000);
    final zip = createZip([p('grande.txt')], p('bomba.zip'), _noReport);
    expect(() => extractZip(zip, p('z1'), maxBytes: 1000), throwsA(anything));
    expect(Directory(p('z1')).existsSync(), isFalse);
    extractZip(zip, p('z2'), maxBytes: 200000);
    expect(File(p('z2/grande.txt')).lengthSync(), 100000);
  });

  test('isWithin resolve ".." antes de comparar', () {
    expect(isWithin('/a/b', '/a/b/c'), isTrue);
    expect(isWithin('/a/b', '/a/b/../../c'), isFalse);
    expect(isWithin('/a/b', '/a/b/x/../y'), isTrue);
    expect(isWithin('/a/b/', '/a/b'), isTrue);
    expect(isWithin('/a/b', '/a/bc'), isFalse);
  });

  test('DLNA: só IP privado literal e controle no próprio aparelho', () {
    expect(isPrivateIPv4('192.168.0.10'), isTrue);
    expect(isPrivateIPv4('10.evil.com'), isFalse);
    expect(isPrivateIPv4('192.168.evil.com'), isFalse);
    expect(isPrivateIPv4('8.8.8.8'), isFalse);
    const desc =
        '<root><device><friendlyName>TV</friendlyName><serviceList><service>'
        '<serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType>'
        '<controlURL>http://203.0.113.5/ctl</controlURL></service></serviceList></device></root>';
    expect(parseDeviceDescription(desc, Uri.parse('http://192.168.0.20:1400/d.xml')), isNull);
  });

  test('jobs rodam em isolate, reportam progresso e podem ser cancelados', () async {
    write('a/1.txt', 'abc');
    write('a/2.txt', 'de');
    final idx = await scanIndexJob(tmp.path).result;
    expect(idx.children(tmp.path).single.size, 5);
    final zip = await zipJob([p('a')], p('a.zip')).result;
    expect(await File(zip).exists(), isTrue);
    final job = contentSearchJob(tmp.path, 'abc', (_) {});
    job.cancel();
    await expectLater(job.result, throwsA(isA<JobCancelled>()));
  });

  test('zip com senha: AES, senha errada recusada sem deixar pasta', () {
    write('segredo/a.txt', 'confidencial');
    final zip = createZip([p('segredo')], p('s.zip'), _noReport, password: 'abc123');
    expect(File(zip).readAsBytesSync().length, greaterThan(0));
    expect(() => extractZip(zip, p('out1'), password: 'errada'), throwsA(predicate(isPasswordError)));
    expect(() => extractZip(zip, p('out2')), throwsA(predicate(isPasswordError)));
    expect(Directory(p('out1')).existsSync(), isFalse);
    extractZip(zip, p('ok'), password: 'abc123');
    expect(File(p('ok/segredo/a.txt')).readAsStringSync(), 'confidencial');
  });

  test('busca no conteúdo acha o trecho em arquivos de texto', () {
    write('docs/receita.txt', 'Ingredientes:\n2 xícaras de farinha\n1 ovo');
    write('docs/outro.md', 'nada aqui');
    write('docs/foto.jpg', 'farinha'); // binário/imagem: ignorado
    final found = searchContent(tmp.path, 'FARINHA', _noReport);
    expect(found.map((i) => baseName(i.path)), ['receita.txt']);
    expect(found.single.snippet, contains('2 xícaras de farinha'));
  });

  test('nome de backup de app é um nome de arquivo válido', () {
    final app = AppInfo.fromMap({
      'package': 'com.x',
      'label': 'Meu App: Pro/2',
      'version': '1.2 beta',
      'apk': '/a.apk',
      'size': 1,
      'installed': 0,
      'updated': 0,
    });
    expect(backupName(app), 'Meu_App_Pro2_1.2_beta');
    expect(validateName('${backupName(app)}.apk'), isNull);
  });

  test('downloader: só http(s) e nome de arquivo seguro', () {
    expect(DownloadTask.parse('file:///etc/passwd'), isNull);
    expect(DownloadTask.parse('content://x/y'), isNull);
    expect(DownloadTask.parse('https://ex.com/a.zip')?.host, 'ex.com');
    final u = Uri.parse('https://ex.com/dir/relat%C3%B3rio.pdf');
    expect(DownloadTask.nameFrom(u, null), 'relatório.pdf');
    expect(DownloadTask.nameFrom(u, 'attachment; filename="../../segredo.txt"'), '.._.._segredo.txt');
    expect(DownloadTask.nameFrom(Uri.parse('https://ex.com/'), null), 'download');
  });

  test('servidor Wi-Fi não sai da pasta compartilhada', () {
    final s = WifiServer(tmp.path);
    expect(s.resolve('docs/a.txt'), p('docs/a.txt'));
    expect(s.resolve(''), tmp.path);
    expect(s.resolve('../fora'), isNull);
    expect(s.resolve('a/../../fora'), isNull);
    expect(s.resolve('C:/Windows'), isNull);
    expect(s.resolve('.nexavault/vault.json'), isNull);
    expect(s.resolve('.NexaTrash'), isNull);
    expect(s.resolve('.nexatrash/abc/foto.jpg'), isNull);
    expect(s.resolve('docs/.NexaTrash/x'), isNull);
    expect(s.resolve('docs/NexaTrash.txt'), p('docs/NexaTrash.txt'));
  });

  test('cofre e lixeira: nenhuma outra grafia do nome passa pelo servidor', () {
    final s = WifiServer(tmp.path);
    // O armazenamento do Android ignora caracteres invisíveis e lê "ſ" como "s"; FAT e Windows cortam o fim.
    for (final name in [
      '.Nexa\u200bVault',
      '.NexaVault\u200d',
      '\u00ad.nexavault',
      '.NexaTra\u017fh',
      '.NexaTrash\ufe0f',
      '.NexaTrash.',
      '.NexaVault. .',
    ]) {
      expect(s.resolve(name), isNull, reason: name);
      expect(s.resolve('docs/$name/x'), isNull, reason: name);
    }
    expect(s.resolve('docs/Nexa Trash 2'), p('docs/Nexa Trash 2'));
  });

  test('cofre e lixeira: um link de dentro da pasta também não leva até eles', () {
    if (Platform.isWindows) return; // criar link exige administrador
    Directory('${tmp.path}/.NexaTrash/files').createSync(recursive: true);
    File('${tmp.path}/.NexaTrash/files/a').writeAsStringSync('x');
    Link('${tmp.path}/atalho').createSync('${tmp.path}/.NexaTrash');
    final s = WifiServer(tmp.path);
    expect(s.resolve('atalho'), isNull);
    expect(s.resolve('atalho/files/a'), isNull);
    expect(s.resolve('atalho/novo.txt'), isNull);
  });

  test('playlist: músicas da mesma pasta, em ordem de nome', () async {
    for (final n in ['b.mp3', 'a.flac', 'capa.jpg', 'c.ogg']) {
      File('${tmp.path}/$n').writeAsStringSync('x');
    }
    final list = await siblingsOfKind('${tmp.path}/b.mp3');
    expect(list.map(baseName), ['a.flac', 'b.mp3', 'c.ogg']);
  });

  test('fila de .ts de vídeo: não inclui código nem TypeScript; .m3u8 fica sozinho', () async {
    final ts = List.generate(376, (i) => i % 188 == 0 ? 0x47 : 0);
    File('${tmp.path}/v0.ts').writeAsBytesSync(ts);
    File('${tmp.path}/v1.ts').writeAsBytesSync(ts);
    File('${tmp.path}/app.ts').writeAsStringSync('export const x = 1;\n' * 20);
    File('${tmp.path}/app.js').writeAsStringSync('x');
    File('${tmp.path}/lista.m3u8').writeAsStringSync('#EXTM3U');
    File('${tmp.path}/notas.bin').writeAsStringSync('x');
    expect((await siblingsOfKind('${tmp.path}/v0.ts')).map(baseName), ['v0.ts', 'v1.ts']);
    expect(await siblingsOfKind('${tmp.path}/lista.m3u8'), ['${tmp.path}/lista.m3u8']);
  });

  test('retomar vídeo: guarda só no meio e esquece perto do início/fim', () {
    const total = Duration(minutes: 10);
    var m = updateResume({}, 'a.mp4', const Duration(minutes: 3), total);
    expect(m['a.mp4'], const Duration(minutes: 3).inMilliseconds);
    m = updateResume(m, 'a.mp4', const Duration(minutes: 9, seconds: 50), total); // terminou
    expect(m.containsKey('a.mp4'), isFalse);
    m = updateResume(m, 'b.mp4', const Duration(seconds: 4), total); // mal começou
    expect(m, isEmpty);
  });

  test('checksums: valores conhecidos e comparação com hash colado', () async {
    final f = File('${tmp.path}/abc.txt')..writeAsStringSync('abc');
    final sums = await fileChecksums(f.path);
    expect(sums['MD5'], '900150983cd24fb0d6963f7d28e17f72');
    expect(sums['SHA-256'], 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    expect(matchChecksum(sums, ' A9993E364706816ABA3E25717850C26C9CD0D89D \n'), 'SHA-1');
    expect(matchChecksum(sums, 'deadbeef'), isNull);
  });

  test('intervalos de páginas do PDF', () {
    expect(parsePageRanges('1-3, 5', 10), [1, 2, 3, 5]);
    expect(parsePageRanges('8-', 10), [8, 9, 10]);
    expect(parsePageRanges('-2 2 4', 10), [1, 2, 4]);
    expect(() => parsePageRanges('11', 10), throwsFormatException);
    expect(() => parsePageRanges('5-2', 10), throwsFormatException);
    expect(() => parsePageRanges('abc', 10), throwsFormatException);
    expect(() => parsePageRanges('  ', 10), throwsFormatException);
  });

  test('fotos para PDF: reduz as grandes, vira JPEG e mantém a proporção', () {
    final big = img.Image(width: 3000, height: 1000);
    final f = File('${tmp.path}/grande.png')..writeAsBytesSync(img.encodePng(big));
    final small = File('${tmp.path}/pequena.png')..writeAsBytesSync(img.encodePng(img.Image(width: 300, height: 400)));
    final out = prepareImagesForPdf([f.path, small.path], (_) {});
    expect((out[0].$2, out[0].$3), (2000, 667));
    expect((out[1].$2, out[1].$3), (300, 400));
    expect(out[0].$1.sublist(0, 2), [0xFF, 0xD8]); // assinatura JPEG
    expect(() => prepareImagesForPdf(['${tmp.path}/nao-existe.png'], (_) {}), throwsA(anything));
  });

  test('legenda embutida: limpa evento ASS, tags e quebras', () {
    expect(cleanSubtitleLine('1,0,Default,,0,0,0,,Segunda fala, ação!'), 'Segunda fala, ação!');
    expect(cleanSubtitleLine(r'3,0,Default,,0,0,0,,{\i1}Itálico{\i0}\NLinha 2'), 'Itálico\nLinha 2');
    expect(cleanSubtitleLine('Texto simples, sem evento'), 'Texto simples, sem evento');
  });

  test('renomear em lote: numerar, substituir, repetidos e troca A↔B', () async {
    expect(planRename(['a.jpg', 'b.png'], const NumberRule('Viagem')).map((r) => r.$1), [
      'Viagem 01.jpg',
      'Viagem 02.png',
    ]);
    expect(planRename(['IMG_1.jpg'], const ReplaceRule('img_', 'Foto ')).single.$1, 'Foto 1.jpg');
    final dup = planRename(['x1.txt', 'x2.txt'], const ReplaceRule('1', '2'));
    expect(dup.map((r) => r.$2), ['Nome repetido', 'Nome repetido']);
    expect(planRename(['a.txt'], const ReplaceRule('a', 'b/c')).single.$2, isNotNull);

    File('${tmp.path}/A.txt').writeAsStringSync('a');
    File('${tmp.path}/B.txt').writeAsStringSync('b');
    File('${tmp.path}/fora.txt').writeAsStringSync('f');
    expect(await applyRename(tmp.path, ['A.txt', 'B.txt'], ['B.txt', 'A.txt']), 2);
    expect(File('${tmp.path}/A.txt').readAsStringSync(), 'b');
    expect(File('${tmp.path}/B.txt').readAsStringSync(), 'a');
    // Não pode sobrescrever arquivo que não está na seleção.
    await expectLater(applyRename(tmp.path, ['A.txt'], ['fora.txt']), throwsA(isA<FileSystemException>()));
    expect(File('${tmp.path}/fora.txt').readAsStringSync(), 'f');
  });

  test('docx: escrever e ler de volta preserva títulos, listas, alinhamento e formatação', () {
    const doc = DocxDocument([
      DocxParagraph([DocxRun('Relatório')], heading: 1),
      DocxParagraph([
        DocxRun('Texto '),
        DocxRun('negrito', bold: true),
        DocxRun(' e '),
        DocxRun('itálico', italic: true),
      ]),
      DocxParagraph([DocxRun('Item <um> & "dois"')], list: 'bullet'),
      DocxParagraph([DocxRun('Passo 1')], list: 'ordered'),
      DocxParagraph([DocxRun('Centro\tcom tab', underline: true, strike: true)], align: 'center'),
      DocxParagraph([]),
    ]);
    final back = readDocx(writeDocx(doc));
    expect(back.lossy, isFalse);
    expect(back.paragraphs.map((p) => p.text), [
      'Relatório',
      'Texto negrito e itálico',
      'Item <um> & "dois"',
      'Passo 1',
      'Centro\tcom tab',
      '',
    ]);
    expect(back.paragraphs[0].heading, 1);
    expect(back.paragraphs[1].runs[1].bold, isTrue);
    expect(back.paragraphs[1].runs[3].italic, isTrue);
    expect(back.paragraphs[2].list, 'bullet');
    expect(back.paragraphs[3].list, 'ordered');
    final r = back.paragraphs[4].runs.single;
    expect((r.underline, r.strike, back.paragraphs[4].align), (true, true, 'center'));
    expect(() => readDocx(Uint8List.fromList([1, 2, 3])), throwsA(anything));
  });

  test('limpeza automática apaga só cache/miniaturas e lixeira antiga', () async {
    final root = await Directory.systemTemp.createTemp('nexa_auto');
    addTearDown(() => root.delete(recursive: true));
    final cache = await Directory.systemTemp.createTemp('nexa_cache');
    addTearDown(() => cache.exists().then((e) => e ? cache.delete(recursive: true) : null));
    final thumb = File(joinPath(joinPath(root.path, '.thumbnails'), 'a.jpg'))..createSync(recursive: true);
    thumb.writeAsBytesSync(List.filled(100, 1));
    final log = File(joinPath(root.path, 'notas.log'))..writeAsStringSync('mantém');
    File(joinPath(cache.path, 'x.tmp')).writeAsBytesSync(List.filled(50, 1));
    final now = DateTime.now().add(const Duration(days: 2)); // cache de hoje ainda pode estar em uso
    final trash = Trash([StorageVolume(path: root.path, label: '', total: 0, free: 0)], home: root.path);
    final old = File(joinPath(root.path, 'velho.txt'))..writeAsStringSync('v');
    final recent = File(joinPath(root.path, 'novo.txt'))..writeAsStringSync('n');
    final oldItem = await trash.moveToTrash(old.path);
    final recentItem = await trash.moveToTrash(recent.path);
    // Envelhece o primeiro item (a data vem do info .json).
    File(oldItem.infoPath).writeAsStringSync(
      File(oldItem.infoPath)
          .readAsStringSync()
          .replaceFirst(RegExp(r'"deletedAt":"[^"]+"'), '"deletedAt":"2026-10-01T00:00:00.000"'),
    );
    final r = await runAutoClean(roots: [root.path], cacheDirs: [cache.path], home: root.path, now: now);
    expect(thumb.existsSync(), isFalse);
    expect(log.existsSync(), isTrue, reason: '.log solto precisa de revisão manual');
    expect(File(joinPath(cache.path, 'x.tmp')).existsSync(), isFalse);
    expect(File(oldItem.storedPath).existsSync(), isFalse);
    expect(File(recentItem.storedPath).existsSync(), isTrue);
    expect(r.files, 3);
  });

  test('Settings: opções novas fazem ida e volta no JSON e têm padrão quando faltam', () {
    const custom = Settings(
      thumbnails: false,
      folderAppIcons: false,
      folderCounts: false,
      volumeAlerts: false,
      homeDir: '/storage/emulated/0/DCIM',
      downloadDir: '/sd/Baixados',
      receiveDir: '/sd/Recebidos',
      resumePlayback: false,
      hwDecoder: false,
      playInBackground: true,
      packFormat: PackFormat.sevenZ,
      trashDays: 7,
    );
    final back = Settings.fromJson(jsonDecode(jsonEncode(custom.toJson())) as Map<String, dynamic>);
    expect(back.toJson(), custom.toJson());

    final d = Settings.fromJson(const {'showHidden': true}); // configurações salvas por versões antigas
    expect(d.showHidden, isTrue);
    expect(
      [d.thumbnails, d.folderAppIcons, d.folderCounts, d.volumeAlerts, d.resumePlayback, d.hwDecoder],
      [true, true, true, true, true, true],
    );
    expect([d.homeDir, d.downloadDir, d.receiveDir], ['', '', '']);
    expect(d.playInBackground, isFalse);
    expect(d.packFormat, PackFormat.zip);
    expect(d.trashDays, 30);
    expect(Settings.fromJson(const {'packFormat': 'rar', 'trashDays': 0}).packFormat, PackFormat.zip);
    expect(Settings.fromJson(const {'trashDays': 0}).trashDays, 1, reason: '0 apagaria tudo da lixeira na hora');
  });

  test('Settings: opções do player e .nomedia fazem ida e volta e têm padrão quando faltam', () {
    const custom = Settings(
      defaultSpeed: 1.5,
      doubleTapSeek: 30,
      videoEnd: VideoEndAction.repeat,
      playerGestures: false,
      openLandscape: false,
      pauseOnNoisy: false,
      respectNomedia: false,
    );
    final back = Settings.fromJson(jsonDecode(jsonEncode(custom.toJson())) as Map<String, dynamic>);
    expect(back.toJson(), custom.toJson());
    expect(back.videoEnd, VideoEndAction.repeat);

    final d = Settings.fromJson(const {});
    expect([d.defaultSpeed, d.doubleTapSeek, d.videoEnd], [1.0, 10, VideoEndAction.next]);
    expect([d.playerGestures, d.openLandscape, d.pauseOnNoisy, d.respectNomedia], [true, true, true, true]);
    expect(Settings.fromJson(const {'videoEnd': 'explodir'}).videoEnd, VideoEndAction.next);
    expect(Settings.fromJson(const {'defaultSpeed': 0}).defaultSpeed, .25);
  });

  test('Settings: apps, editor, FTP e servidores fazem ida e volta e têm padrão quando faltam', () {
    const custom = Settings(
      backupBeforeUninstall: true,
      appBackupDir: '/sd/APKs',
      offerCleanAppFolders: false,
      editorFontSize: 18,
      editorWrap: false,
      editorLineNumbers: false,
      ftpPort: 2221,
      lockServers: true,
      syncEdited: false,
    );
    final back = Settings.fromJson(jsonDecode(jsonEncode(custom.toJson())) as Map<String, dynamic>);
    expect(back.toJson(), custom.toJson());

    final d = Settings.fromJson(const {});
    expect([d.backupBeforeUninstall, d.appBackupDir, d.offerCleanAppFolders], [false, '', true]);
    expect([d.editorFontSize, d.editorWrap, d.editorLineNumbers], [14, true, true]);
    expect([d.ftpPort, d.lockServers, d.syncEdited], [0, false, true]);
    expect(Settings.fromJson(const {'editorFontSize': 99}).editorFontSize, 20);
    expect(Settings.fromJson(const {'ftpPort': 21}).ftpPort, 1025, reason: 'porta privilegiada não abre no Android');
  });

  test('clampFtpPort: 0 = automática; fixas ficam entre 1025 e 65534', () {
    expect([clampFtpPort(0), clampFtpPort(-5)], [0, 0]);
    expect([clampFtpPort(1), clampFtpPort(1024), clampFtpPort(1025)], [1025, 1025, 1025]);
    expect(
      [clampFtpPort(2121), clampFtpPort(65534), clampFtpPort(65535), clampFtpPort(99999)],
      [2121, 65534, 65534, 65534],
    );
  });

  test('appLeftoverDirs lista só as pastas do pacote que existem', () {
    final root = Directory.systemTemp.createTempSync('nexa_leftover');
    addTearDown(() => root.deleteSync(recursive: true));
    for (final sub in ['media', 'obb']) {
      Directory(joinPath(joinPath(joinPath(root.path, 'Android'), sub), 'com.exemplo')).createSync(recursive: true);
    }
    Directory(joinPath(joinPath(joinPath(root.path, 'Android'), 'data'), 'com.outro')).createSync(recursive: true);
    expect(appLeftoverDirs(root.path, 'com.exemplo').map((p) => baseName(parentOf(p))), ['media', 'obb']);
    expect(appLeftoverDirs(root.path, 'com.nada'), isEmpty);
  });

  test('filesOfKind pula pastas com .nomedia (e subpastas) só quando pedido', () {
    final root = Directory.systemTemp.createTempSync('nexa_nomedia');
    addTearDown(() => root.deleteSync(recursive: true));
    File(joinPath(root.path, 'foto.jpg')).writeAsStringSync('x');
    final hidden = Directory(joinPath(root.path, 'Figurinhas'))..createSync();
    File(joinPath(hidden.path, '.nomedia')).writeAsStringSync('');
    File(joinPath(hidden.path, 'sticker.jpg')).writeAsStringSync('x');
    final nested = Directory(joinPath(hidden.path, 'Antigas'))..createSync();
    File(joinPath(nested.path, 'velha.jpg')).writeAsStringSync('x');

    List<String> names({required bool skip}) =>
        [for (final i in scanIndexSync(root.path).filesOfKind(root.path, FileKind.image, skipNomedia: skip)) i.name]
          ..sort();
    expect(names(skip: true), ['foto.jpg']);
    expect(names(skip: false), ['foto.jpg', 'sticker.jpg', 'velha.jpg']);
  });

  test('configuredDir usa a pasta escolhida só se ela ainda existe', () {
    final dir = Directory.systemTemp.createTempSync('nexa_dir');
    addTearDown(() => dir.deleteSync(recursive: true));
    expect(configuredDir('', '/padrao'), '/padrao');
    expect(configuredDir(dir.path, '/padrao'), dir.path);
    expect(configuredDir(joinPath(dir.path, 'apagada'), '/padrao'), '/padrao');
  });

  test('planSync copia só o que falta e separa conflitos', () {
    final local = {'a.jpg': 10, 'fotos/b.jpg': 20, 'c.txt': 5};
    final remote = {'a.jpg': 10, 'c.txt': 7, 'd.pdf': 3};
    final up = planSync(local, remote, SyncMode.upload);
    expect(
      [up.upload, up.download, up.conflicts],
      [
        ['fotos/b.jpg'],
        <String>[],
        ['c.txt'],
      ],
    );
    final down = planSync(local, remote, SyncMode.download);
    expect(
      [down.upload, down.download],
      [
        <String>[],
        ['d.pdf'],
      ],
    );
    final both = planSync(local, remote, SyncMode.both);
    expect(
      [both.upload, both.download],
      [
        ['fotos/b.jpg'],
        ['d.pdf'],
      ],
    );
    expect(planSync({'x': 1}, {'x': 1}, SyncMode.both).isEmpty, isTrue);
  });

  test('runSync cria subpastas no servidor e baixa o que falta', () async {
    final local = await Directory.systemTemp.createTemp('nexa_sync_l');
    final server = await Directory.systemTemp.createTemp('nexa_sync_r');
    addTearDown(() async {
      await local.delete(recursive: true);
      await server.delete(recursive: true);
    });
    File(joinPath(local.path, 'fotos/2026/a.jpg'.replaceAll('/', Platform.pathSeparator)))
      ..createSync(recursive: true)
      ..writeAsStringSync('aaa');
    File(joinPath(server.path, 'doc.txt')).writeAsStringSync('dd');
    File(joinPath(server.path, '..evil')).writeAsStringSync('x'); // nome estranho mas seguro
    final fs = _DirFs(server.path);
    final (remote, dirs) = await listRemoteTree(fs, '/');
    final plan = planSync(await listLocalTree(local.path), remote, SyncMode.both);
    final failed = await runSync(fs, local.path, '/', plan, dirs, (_, _, _) {});
    expect(failed, isEmpty);
    expect(File(joinPath(server.path, 'fotos/2026/a.jpg')).readAsStringSync(), 'aaa');
    expect(File(joinPath(local.path, 'doc.txt')).readAsStringSync(), 'dd');
    expect(
      planSync(await listLocalTree(local.path), (await listRemoteTree(fs, '/')).$1, SyncMode.both).isEmpty,
      isTrue,
    );
  });

  test('arquivos redundantes e pastas vazias', () {
    final root = Directory.systemTemp.createTempSync('nexa_report');
    addTearDown(() => root.deleteSync(recursive: true));
    void put(String rel, int bytes, {DateTime? at}) {
      final f = File(joinPath(root.path, rel.replaceAll('/', Platform.pathSeparator)))..createSync(recursive: true);
      f.writeAsBytesSync(List.filled(bytes, 1));
      if (at != null) f.setLastModifiedSync(at);
    }

    final now = DateTime(2026, 12, 12);
    put('DCIM/a.jpg', 300, at: now.subtract(const Duration(days: 1)));
    put('Music/b.mp3', 200, at: now.subtract(const Duration(days: 30)));
    put('Download/x.tmp', 10, at: now.subtract(const Duration(days: 30)));
    put('Download/vazio.txt', 0, at: now.subtract(const Duration(days: 30)));
    put('Pictures/.thumbnails/t.jpg', 50, at: now.subtract(const Duration(days: 30)));
    put('Android/data/app/cache.tmp', 5, at: now.subtract(const Duration(days: 30)));
    Directory(joinPath(root.path, 'Vazia')).createSync();
    final found = redundantFiles(scanIndexSync(root.path), root.path);
    expect(found.map((i) => baseName(i.path)).toSet(), {'x.tmp', 'vazio.txt', 'Vazia'});
  });

  test('filtro de áudio: vazio no original, equalizador, reforço e atraso', () {
    expect(audioFilterGraph(), '');
    expect(audioFilterGraph(gains: const [6, 0, 0, 0, 0]), 'equalizer=f=60:t=o:w=1.5:g=6');
    expect(audioFilterGraph(boost: 1.5), 'volume=1.50,alimiter=limit=0.95');
    expect(audioFilterGraph(boost: .5), 'volume=0.50');
    expect(audioFilterGraph(delayMs: 300, boost: 1), 'adelay=300:all=1');
  });

  test('remetente: descobre, envia pasta, recusa e barra nomes perigosos', () async {
    final src = await Directory.systemTemp.createTemp('nexa_send');
    final dst = await Directory.systemTemp.createTemp('nexa_recv');
    addTearDown(() async {
      await src.delete(recursive: true);
      await dst.delete(recursive: true);
    });
    final album = Directory(joinPath(src.path, 'Album'))..createSync();
    File(joinPath(album.path, 'a.jpg')).writeAsBytesSync(List.filled(1000, 7));
    File(joinPath(src.path, 'nota.txt')).writeAsStringSync('oi');
    var allow = true;
    NearbyOffer? seen;
    final receiver = NearbyReceiver(
      name: 'Teste',
      saveDir: joinPath(dst.path, 'Nexa Recebidos'),
      accept: (o) async {
        expect(o.host, '127.0.0.1');
        seen = o;
        return allow;
      },
    );
    final done = Completer<List<String>>();
    receiver.onDone = (_, saved) => done.complete(saved);
    await receiver.start(udpPort: 45999);
    addTearDown(receiver.stop);
    final peers = await discoverPeers(targets: [InternetAddress.loopbackIPv4], port: 45999);
    expect(peers.single.name, 'Teste');
    String? code;
    await sendToPeer(
      peers.single,
      [album.path, joinPath(src.path, 'nota.txt')],
      senderName: 'Eu',
      confirmCode: (c) async {
        code = c;
        return true;
      },
    );
    final saved = await done.future;
    expect(code, matches(RegExp(r'^\d{3} \d{3}$')));
    expect(seen!.code, code); // as duas telas mostram o mesmo código
    expect(saved.length, 2);
    expect(seen!.sender, 'Eu');
    final inbox = joinPath(dst.path, 'Nexa Recebidos'); // pasta que ainda não existia
    expect(File(joinPath(joinPath(inbox, 'Album'), 'a.jpg')).lengthSync(), 1000);
    expect(File(joinPath(inbox, 'nota.txt')).readAsStringSync(), 'oi');
    allow = false;
    await expectLater(
      sendToPeer(peers.single, [joinPath(src.path, 'nota.txt')], senderName: 'Eu', confirmCode: (_) async => true),
      throwsA(isA<NearbyRejected>()),
    );
    // Quem envia não confirmou o código: nem a lista de arquivos sai daqui.
    seen = null;
    allow = true;
    expect(
      await sendToPeer(
        peers.single,
        [joinPath(src.path, 'nota.txt')],
        senderName: 'Eu',
        confirmCode: (_) async => false,
      ),
      isFalse,
    );
    expect(seen, isNull);
    expect(isSafeRelativeName('../fora.txt'), isFalse);
    expect(isSafeRelativeName('/etc/passwd'), isFalse);
    expect(isSafeRelativeName('C:/x'), isFalse);
    expect(isSafeRelativeName('pasta/ok.txt'), isTrue);
  });

  test('S3: assinatura SigV4 confere com os exemplos da AWS', () {
    const key = 'AKIAIOSFODNN7EXAMPLE', secret = 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY';
    final getObject = sigV4Authorization(
      method: 'GET',
      path: '/test.txt',
      query: const {},
      headers: const {
        'host': 'examplebucket.s3.amazonaws.com',
        'range': 'bytes=0-9',
        'x-amz-content-sha256': emptySha256,
        'x-amz-date': '20130524T000000Z',
      },
      payloadHash: emptySha256,
      accessKey: key,
      secretKey: secret,
      region: 'us-east-1',
      date: '20130524T000000Z',
    );
    expect(getObject, endsWith('Signature=f0e8bdb87c964420e857bd35b5d6ed310bd44f0170aba48dd91039c6036bdb41'));
    expect(getObject, contains('SignedHeaders=host;range;x-amz-content-sha256;x-amz-date'));
    final list = sigV4Authorization(
      method: 'GET',
      path: '/',
      query: const {'max-keys': '2', 'prefix': 'J'},
      headers: const {
        'host': 'examplebucket.s3.amazonaws.com',
        'x-amz-content-sha256': emptySha256,
        'x-amz-date': '20130524T000000Z',
      },
      payloadHash: emptySha256,
      accessKey: key,
      secretKey: secret,
      region: 'us-east-1',
      date: '20130524T000000Z',
    );
    expect(list, endsWith('Signature=34b48302e7b5fa45bde8084f4b7868a86f0a534bc59db6670ed5711ef69dc6f7'));
    expect(s3RegionOf('s3.sa-east-1.amazonaws.com'), 'sa-east-1');
    expect(s3RegionOf('s3.us-west-004.backblazeb2.com'), 'us-west-004');
    expect(s3RegionOf('abc.r2.cloudflarestorage.com'), 'auto');
    expect(awsEncode('a b/ç', keepSlash: true), 'a%20b/%C3%A7');
  });

  test('backup automático cria a pasta remota e só envia o que falta', () async {
    final local = await Directory.systemTemp.createTemp('nexa_bk_l');
    final server = await Directory.systemTemp.createTemp('nexa_bk_r');
    addTearDown(() async {
      await local.delete(recursive: true);
      await server.delete(recursive: true);
    });
    File(joinPath(local.path, 'foto1.jpg')).writeAsStringSync('1');
    File(joinPath(local.path, 'foto2.jpg')).writeAsStringSync('22');
    final rule = BackupRule(
      id: 'x',
      localDir: local.path,
      server: const RemoteServer(kind: RemoteKind.webdav, host: 'h'),
      remoteDir: '/Backup/Camera',
    );
    final fs = _DirFs(server.path);
    expect(await backupInto(fs, rule), '2 arquivos enviados');
    expect(File(joinPath(server.path, 'Backup/Camera/foto2.jpg')).readAsStringSync(), '22');
    File(joinPath(local.path, 'foto3.jpg')).writeAsStringSync('333');
    expect(await backupInto(fs, rule), '1 arquivo enviado');
    expect(await backupInto(fs, rule), 'Nada novo para enviar');
    final json = BackupRule.fromJson(rule.withResult(DateTime(2026), 'ok').toJson());
    expect((json.remoteDir, json.lastResult, json.server.kind), ('/Backup/Camera', 'ok', RemoteKind.webdav));
  });

  test('procurar na rede acha a porta aberta e ignora a fechada', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    final hosts = await scanLan(['127.0.0.1'], ports: {server.port: RemoteKind.ftp, 1: RemoteKind.smb});
    expect(hosts.single.ip, '127.0.0.1');
    expect(hosts.single.services, {RemoteKind.ftp});
  });

  test('GIF animado com um quadro por imagem e repetição infinita', () {
    final frames = [
      for (final c in [0xFF0000, 0x00FF00, 0x0000FF])
        img.encodeJpg(img.Image(width: 16, height: 9)..clear(img.ColorRgb8(c >> 16, (c >> 8) & 255, c & 255))),
    ];
    final gif = framesToGif(frames, fps: 10);
    expect(String.fromCharCodes(gif.take(6)), 'GIF89a');
    final anim = img.decodeGif(gif)!;
    expect(anim.numFrames, 3);
    expect(anim.width, 16);
  });

  test('transmitir: servidor com Range, descrição DLNA e comandos para a TV', () async {
    expect(MediaServer.parseRange('bytes=0-9', 100), (0, 9));
    expect(MediaServer.parseRange('bytes=90-', 100), (90, 99));
    expect(MediaServer.parseRange('bytes=-10', 100), (90, 99));
    expect(MediaServer.parseRange('bytes=200-', 100), isNull);

    final dir = await Directory.systemTemp.createTemp('nexa_cast');
    addTearDown(() => dir.delete(recursive: true));
    final f = File(joinPath(dir.path, 'filme.mp4'))..writeAsBytesSync(List.generate(100, (i) => i));
    final media = MediaServer();
    addTearDown(media.close);
    final url = await media.publish(f.path, host: '127.0.0.1');
    final client = HttpClient();
    addTearDown(client.close);
    final req = await client.getUrl(Uri.parse(url));
    req.headers.set('range', 'bytes=10-19');
    final res = await req.close();
    expect(res.statusCode, 206);
    expect(await res.fold<List<int>>([], (a, b) => a..addAll(b)), List.generate(10, (i) => i + 10));
    final bad = await (await client.getUrl(Uri.parse(url.replaceFirst(RegExp(r'/[0-9a-f]{16}/'), '/0000/')))).close();
    expect(bad.statusCode, 404);

    const desc =
        '<root><device><friendlyName>TV Sala</friendlyName><serviceList>'
        '<service><serviceType>urn:schemas-upnp-org:service:RenderingControl:1</serviceType><controlURL>/rc</controlURL></service>'
        '<service><serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType><controlURL>/upnp/av</controlURL></service>'
        '</serviceList></device></root>';

    // "TV" falsa: guarda as ações recebidas e responde posição 0:01:05 de 0:10:00.
    final actions = <String>[];
    final tv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(tv.close);
    tv.listen((r) async {
      final body = await utf8.decoder.bind(r).join();
      actions.add(r.headers.value('soapaction')!.split('#').last.replaceAll('"', ''));
      if (body.contains('SetAVTransportURI')) expect(body, contains('TV &amp;'), reason: 'metadados escapados');
      r.response.write('<RelTime>0:01:05</RelTime><TrackDuration>0:10:00</TrackDuration>');
      await r.response.close();
    });
    final r = parseDeviceDescription(desc, Uri.parse('http://127.0.0.1:${tv.port}/desc.xml'))!;
    expect(r.name, 'TV Sala');
    expect(r.controlUrl.path, '/upnp/av');
    final ctl = DlnaControl(r);
    addTearDown(ctl.close);
    await ctl.load(url, 'TV & filme', 'video/mp4');
    expect(await ctl.position(), (const Duration(minutes: 1, seconds: 5), const Duration(minutes: 10)));
    expect(actions, ['Stop', 'SetAVTransportURI', 'Play', 'GetPositionInfo']);
    expect(formatHms(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
  });

  test('transmitir: TV lenta no primeiro SetAVTransportURI não derruba o load', () async {
    // TV acordando: a primeira abertura demora além do prazo; a repetição tem de salvar a transmissão.
    final actions = <String>[];
    var slowOnce = true;
    final tv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(tv.close);
    tv.listen((r) async {
      await utf8.decoder.bind(r).join();
      final action = r.headers.value('soapaction')!.split('#').last.replaceAll('"', '');
      actions.add(action);
      if (action == 'SetAVTransportURI' && slowOnce) {
        slowOnce = false;
        await Future<void>.delayed(const Duration(seconds: 2)); // passa do prazo curto do teste
      }
      try {
        r.response.write('<ok/>');
        await r.response.close();
      } on Object {
        // o cliente já desistiu dessa tentativa; a próxima é que vale
      }
    });
    final ctl = DlnaControl(
      DlnaRenderer(name: 'TV Lenta', controlUrl: Uri.parse('http://127.0.0.1:${tv.port}/upnp/av'), host: '127.0.0.1'),
      loadTimeout: const Duration(milliseconds: 300),
      retryDelays: const [Duration(milliseconds: 10), Duration(milliseconds: 10)],
    );
    addTearDown(ctl.close);
    await ctl.load('http://127.0.0.1/filme.mp4', 'filme', 'video/mp4');
    expect(actions, ['Stop', 'SetAVTransportURI', 'SetAVTransportURI', 'Play']);
  });

  test('transmitir: corpo da resposta travado também estoura o prazo e repete', () async {
    // TV manda os cabeçalhos e trava no meio do corpo: sem prazo na leitura, o load pendurava pra sempre.
    final actions = <String>[];
    var hangOnce = true;
    final tv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => tv.close(force: true));
    tv.listen((r) async {
      await utf8.decoder.bind(r).join();
      final action = r.headers.value('soapaction')!.split('#').last.replaceAll('"', '');
      actions.add(action);
      if (action == 'SetAVTransportURI' && hangOnce) {
        hangOnce = false;
        r.response.write('<parcial');
        await r.response.flush();
        await Future<void>.delayed(const Duration(seconds: 2)); // corpo nunca termina dentro do prazo
      }
      try {
        r.response.write('<ok/>');
        await r.response.close();
      } on Object {
        // o cliente já desistiu dessa tentativa; a próxima é que vale
      }
    });
    final ctl = DlnaControl(
      DlnaRenderer(name: 'TV Travada', controlUrl: Uri.parse('http://127.0.0.1:${tv.port}/upnp/av'), host: '127.0.0.1'),
      loadTimeout: const Duration(milliseconds: 300),
      retryDelays: const [Duration(milliseconds: 10), Duration(milliseconds: 10)],
    );
    addTearDown(ctl.close);
    await ctl.load('http://127.0.0.1/filme.mp4', 'filme', 'video/mp4');
    expect(actions, ['Stop', 'SetAVTransportURI', 'SetAVTransportURI', 'Play']);
  });

  test('transmitir: recusa da TV não é repetida, erro de conexão é', () async {
    var calls = 0;
    await expectLater(
      retryDlna(() async {
        calls++;
        throw const DlnaPermanentException('recusou');
      }, delays: const [Duration.zero, Duration.zero]),
      throwsA(isA<DlnaPermanentException>()),
    );
    expect(calls, 1);
    // Conexão fechada no meio da resposta (TV reiniciando) é HttpException, mas repetir resolve.
    calls = 0;
    final ok = await retryDlna(() async {
      if (++calls < 3) throw const HttpException('Connection closed before full header was received');
      return 'foi';
    }, delays: const [Duration.zero, Duration.zero]);
    expect((ok, calls), ('foi', 3));
    // Controle fechado (usuário saiu da tela) não manda mais nada pra TV, nem repetindo.
    final ctl = DlnaControl(
      DlnaRenderer(name: 'TV', controlUrl: Uri.parse('http://127.0.0.1:9/upnp/av'), host: '127.0.0.1'),
      retryDelays: const [Duration.zero, Duration.zero],
    );
    ctl.close();
    await expectLater(ctl.load('http://127.0.0.1/filme.mp4', 'filme', 'video/mp4'), throwsStateError);
  });

  test('limpador acha restos de apps desinstalados em Android/media', () {
    final root = Directory.systemTemp.createTempSync('nexa_left');
    addTearDown(() => root.deleteSync(recursive: true));
    File(joinPath(root.path, 'Android/media/com.velho.app/a.bin'.replaceAll('/', Platform.pathSeparator)))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(50, 1));
    Directory(joinPath(root.path, 'Android/media/com.whatsapp'.replaceAll('/', Platform.pathSeparator)))
        .createSync(recursive: true);
    final groups = findJunk(root.path, const [], _noReport, installed: {'com.whatsapp'});
    final left = groups.singleWhere((g) => g.title.startsWith('Restos')).items.single;
    expect((baseName(left.path), left.size, left.isDir), ('com.velho.app', 50, true));
    expect(findJunk(root.path, const [], _noReport).any((g) => g.title.startsWith('Restos')), isFalse);
  });
}

/// "Servidor" de teste: uma pasta local exposta como RemoteFs.
class _DirFs implements RemoteFs {
  _DirFs(this.root);
  final String root;
  String _abs(String p) => joinPath(root, p.replaceFirst(RegExp('^/'), ''));

  @override
  Future<List<RemoteEntry>> list(String path) async => [
    for (final e in Directory(_abs(path)).listSync())
      RemoteEntry(
        path: remoteJoin(path, baseName(e.path)),
        isDir: e is Directory,
        size: e is File ? e.lengthSync() : 0,
      ),
  ];
  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) =>
      File(_abs(entry.path)).copy(joinPath(localDir, entry.name));
  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) =>
      File(localFile).copy(joinPath(_abs(remoteDir), baseName(localFile)));
  @override
  Future<void> mkdir(String path) => Directory(_abs(path)).create();
  @override
  Future<void> delete(RemoteEntry entry) => File(_abs(entry.path)).delete();
  @override
  Future<void> rename(RemoteEntry entry, String newName) => throw UnimplementedError();
  @override
  Future<void> close() async {}
}
