import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/overview.dart';
import 'package:nexa_files/core/storage_index.dart';

void main() {
  late Directory tmp;
  late String root;
  final now = DateTime(2026, 12, 12);
  String p(String rel) => joinPath(root, rel.replaceAll('/', Platform.pathSeparator));
  void put(String rel, int bytes, {int daysAgo = 30}) {
    final f = File(p(rel))..createSync(recursive: true);
    f.openSync(mode: FileMode.write)
      ..truncateSync(bytes)
      ..closeSync();
    f.setLastModifiedSync(now.subtract(Duration(days: daysAgo)));
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nexa_overview_');
    root = joinPath(tmp.path, 'raiz');
    put('Download/a.zip', 600);
    put('Download/Sub/b.pdf', 200, daysAgo: 1);
    put('DCIM/Camera/c.jpg', 100, daysAgo: 2);
    put('solto.txt', 100);
    put('Android/media/com.whatsapp/WhatsApp/w.jpg', 60, daysAgo: 0); // dados de app: fora dos recentes
    put('Android/data/com.spotify.music/cache/s.bin', 30);
    put('Spotify/x.mp3', 20);
    put('.oculto/y.txt', 5, daysAgo: 0);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('folderSizes: maiores primeiro, fatia do total e contagens recursivas', () {
    final idx = scanIndexSync(root);
    final entries = folderSizes(idx, root, whole: 2000);
    expect(entries.first.item.name, 'Download');
    expect(entries.first.item.size, 800);
    expect(entries.first.share, closeTo(.4, 1e-9));
    expect((entries.first.files, entries.first.dirs), (2, 1));
    final file = entries.firstWhere((e) => e.item.name == 'solto.txt');
    expect((file.item.isDir, file.files, file.dirs, file.share), (false, 0, 0, .05));
    expect(folderSizes(idx, root, whole: 0).first.share, 0); // sem total: nada de divisão por zero
    expect(folderSizes(idx, p('nao/existe'), whole: 10), isEmpty);
  });

  test('recentSummary: soma da semana, mais novos primeiro, sem ocultos nem Android/', () {
    final r = recentSummary(scanIndexSync(root), root, now: now);
    expect((r.count, r.size), (2, 300));
    expect(r.newest.map((i) => i.name), ['b.pdf', 'c.jpg']);
  });

  test('appFolders: agrupa Android/* e pastas da raiz pelo app', () {
    final apps = appFolders(
      scanIndexSync(root),
      root,
      apps: {'com.spotify.music': 'Spotify', 'com.android.download': 'Download'},
    );
    expect(apps.map((a) => (a.label, a.size, a.files, a.folders.length)), [
      ('com.whatsapp', 60, 1, 1), // não instalado: fica o pacote
      ('Spotify', 50, 2, 2), // Android/data + pasta "Spotify" na raiz
    ]);
    // "Download" é pasta do sistema, mesmo havendo um app com esse nome.
    expect(apps.any((a) => a.package == 'com.android.download'), isFalse);
  });
}
