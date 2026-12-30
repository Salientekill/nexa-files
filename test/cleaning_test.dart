import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/app_storage.dart';
import 'package:nexa_files/core/app_usage.dart';
import 'package:nexa_files/core/apps.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/old_prints.dart';
import 'package:nexa_files/core/organize.dart';
import 'package:nexa_files/core/vault_attempts.dart';

String _name(OrganizeGroup g) => switch (g) {
  OrganizeGroup.documents => 'Documentos',
  OrganizeGroup.images => 'Imagens',
  _ => g.name,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('limpeza');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tmp.path,
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  group('organizar', () {
    late String dir;
    String put(String name, {String text = 'x', DateTime? at}) {
      final f = File(joinPath(dir, name))..createSync(recursive: true);
      f
        ..writeAsStringSync(text)
        ..setLastModifiedSync(at ?? DateTime(2026, 11, 5));
      return f.path;
    }

    setUp(() => dir = (Directory(joinPath(tmp.path, 'Download'))..createSync()).path);

    test('lista só os soltos e deixa de fora o que ainda baixa', () async {
      put('a.pdf');
      put('.oculto');
      put('b.zip.crdownload');
      put('c.mp4');
      put('c.mp4.part');
      put('sub/d.pdf');
      put('agora.jpg', at: DateTime.now());
      final hidden = put('escondido.jpg');
      final files = await looseFiles(dir, hidden: [hidden]);
      expect([for (final f in files) baseName(f.path)], ['a.pdf']);
    });

    test('separa por tipo e por mês', () async {
      put('a.pdf');
      put('b.apk');
      put('c.jpg', at: DateTime(2026, 9, 2));
      put('d.qualquer');
      final files = await looseFiles(dir);
      final type = organizeParts(files, OrganizeBy.type);
      expect(
        [for (final p in type) p.group],
        [OrganizeGroup.documents, OrganizeGroup.images, OrganizeGroup.installers, OrganizeGroup.others],
      );
      expect([for (final p in type) p.wanted], [true, true, true, false]);
      final month = organizeParts(files, OrganizeBy.month);
      expect([for (final p in month) p.month], [DateTime(2026, 11), DateTime(2026, 9)]);
    });

    test('move sem passar por cima, aproveita a pasta que existe e desfaz tudo', () async {
      final a = put('a.pdf', text: 'novo'), c = put('c.jpg');
      put('documentos/a.pdf', text: 'velho');
      final files = await looseFiles(dir);
      final done = await organizeFiles(organizeTargets(dir, files, OrganizeBy.type, _name));
      expect(done.failed, 0);
      expect(File(joinPath(joinPath(dir, 'documentos'), 'a.pdf')).readAsStringSync(), 'velho');
      expect(baseName(done.moves[a]!), 'a (1).pdf');
      expect(File(done.moves[a]!).readAsStringSync(), 'novo');
      expect(File(c).existsSync(), false);

      final back = await undoOrganize(done.moves);
      expect(back.failed, 0);
      expect(File(a).readAsStringSync(), 'novo');
      expect(File(c).existsSync(), true);
      expect(Directory(joinPath(dir, 'Imagens')).existsSync(), false);
      expect(File(joinPath(joinPath(dir, 'documentos'), 'a.pdf')).existsSync(), true);
    });

    test('tipo e mês juntos; desfazer não perde o que sumiu nem troca o que chegou', () async {
      final a = put('a.pdf', text: 'meu'), b = put('b.pdf');
      final files = await looseFiles(dir);
      final done = await organizeFiles(organizeTargets(dir, files, OrganizeBy.both, _name));
      expect(done.moves[a], joinPath(joinPath(joinPath(dir, 'Documentos'), '2026-11'), 'a.pdf'));
      File(done.moves[b]!).deleteSync();
      put('a.pdf', text: 'outro');
      final back = await undoOrganize(done.moves);
      expect((back.moves.length, back.failed), (1, 1));
      expect(File(a).readAsStringSync(), 'outro');
      expect(File(joinPath(dir, 'a (1).pdf')).readAsStringSync(), 'meu');
      expect(Directory(joinPath(dir, 'Documentos')).existsSync(), false);
    });

    test('a última organização fica guardada', () async {
      expect(await OrganizeLog.load(), isEmpty);
      await OrganizeLog.save({'a': 'b'});
      expect(await OrganizeLog.load(), {'a': 'b'});
    });
  });

  test('prints antigos: por idade, sem favoritos, ocultos nem vídeos', () {
    final now = DateTime(2026, 12, 30);
    AnalysisItem item(String name, DateTime at) => AnalysisItem(path: '/s/Screenshots/$name', size: 10, modified: at);
    final list = oldPrintsOf(
      [
        item('novo.png', DateTime(2026, 12, 20)),
        item('velho.png', DateTime(2025, 1, 1)),
        item('meio.png', DateTime(2026, 10, 1)),
        item('fav.png', DateTime(2025, 1, 1)),
        item('tela.mp4', DateTime(2025, 1, 1)),
        AnalysisItem(path: '/s/oculta/x.png', size: 1, modified: DateTime(2025, 1, 1)),
      ],
      now,
      keep: {'/s/Screenshots/fav.png'},
      hidden: ['/s/oculta'],
    );
    expect([for (final p in list) p.item.name], ['velho.png', 'meio.png']);
  });

  test('apps sem uso: só os que a pessoa instalou, há tempo, e que não trabalham sozinhos', () {
    final now = DateTime(2026, 12, 30), old = DateTime(2024);
    AppInfo app(String p, {DateTime? installed, bool system = false, bool launchable = true}) => AppInfo(
      package: p,
      label: p,
      version: '1',
      apk: '/a',
      splits: const [],
      size: 5,
      installed: installed ?? old,
      updated: old,
      system: system,
      launchable: launchable,
    );
    final list = unusedApps(
      [
        app('parado'),
        app('usado'),
        app('nunca', installed: DateTime(2026, 6)),
        app('recente', installed: DateTime(2026, 12)),
        app('teclado'),
        app('sistema', system: true),
        app('semtela', launchable: false),
        app('nexa'),
      ],
      (last: {'parado': DateTime(2026, 1, 30), 'usado': DateTime(2026, 12, 1)}, working: {'teclado'}),
      const [AppStorageInfo(package: 'nunca', label: '', system: false, app: 50, data: 40, cache: 10)],
      self: 'nexa',
      now: now,
    );
    expect([for (final u in list) (u.app.package, u.size)], [('nunca', 100), ('parado', 5)]);
    expect(neverOpened(list[0], now), true);
    expect(neverOpened(list[1], now), false);
  });

  test('cofre: guarda os erros, perdoa os da própria pessoa e lembra o que já foi visto', () async {
    final t = DateTime(2026, 12, 29, 21, 14);
    await VaultAttempts.failed(t);
    await VaultAttempts.failed(t.add(const Duration(minutes: 2)));
    await VaultAttempts.opened(t.add(const Duration(hours: 9)));
    expect((await VaultAttempts.read()).fresh.length, 2);
    await VaultAttempts.markSeen();
    final later = t.add(const Duration(days: 1));
    await VaultAttempts.failed(later);
    await VaultAttempts.opened(later.add(const Duration(seconds: 20)));
    final (:fresh, :all) = await VaultAttempts.read();
    expect((fresh.length, all.length), (0, 2));
  });
}
