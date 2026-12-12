import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/file_kinds.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/insights.dart';
import 'package:nexa_files/core/storage_history.dart';
import 'package:nexa_files/core/storage_index.dart';

const mb = 1024 * 1024;

void main() {
  group('recomendações a partir do índice', () {
    late Directory tmp;
    late String root;
    final now = DateTime(2026, 12, 12);
    String p(String rel) => joinPath(root, rel.replaceAll('/', Platform.pathSeparator));
    void put(String rel, int bytes, {DateTime? modified}) {
      final f = File(p(rel))..createSync(recursive: true);
      // truncate estende sem escrever (rápido mesmo para 120 MB).
      f.openSync(mode: FileMode.write)
        ..truncateSync(bytes)
        ..closeSync();
      f.setLastModifiedSync(modified ?? now.subtract(const Duration(days: 1)));
    }

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('nexa_insights_');
      root = joinPath(tmp.path, 'raiz');
      put('Download/velho.zip', 300, modified: now.subtract(const Duration(days: 200)));
      put('Download/novo.pdf', 100);
      put('Pictures/Screenshots/s1.png', 50);
      put('Pictures/Screenshots/nota.txt', 10); // não é mídia
      put('Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Images/a.jpg', 70);
      put('Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Images/Sent/b.jpg', 30);
      put('Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Video/v.mp4', 90);
      put('Telegram/Telegram Documents/d.pdf', 40);
      put('Movies/grande.mp4', 120 * mb, modified: now.subtract(const Duration(days: 800)));
      put('Copias/um.bin', 2 * mb);
      put('Copias/dois.bin', 2 * mb);
      put('Logs/x.log', 20);
      put('DCIM/.thumbnails/t.jpg', 5);
      put('Apps/app.apk', 60);
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    Recommendation of(Insights i, RecKind k) => i.recommendations.firstWhere((r) => r.kind == k);

    test('tamanhos e contagens de cada card', () {
      final insights = computeInsights(scanIndexSync(root), root, now: now);
      (int, int) sc(RecKind k) => (of(insights, k).size, of(insights, k).count);
      expect(sc(RecKind.oldDownloads), (300, 1));
      expect(sc(RecKind.screenshots), (50, 1));
      expect(sc(RecKind.messengers), (230, 4));
      expect(sc(RecKind.large), (120 * mb, 1));
      expect(sc(RecKind.videos), (120 * mb, 1));
      expect(sc(RecKind.oldFiles), (120 * mb, 1));
      expect(sc(RecKind.junk), (25, 2)); // log + miniatura; o APK tem card próprio
      expect(of(insights, RecKind.duplicates).estimate, (2 * mb, 2));
      expect([for (final a in insights.apkFiles) a.name], ['app.apk']);
      final idx = scanIndexSync(root);
      computeInsights(idx, root, now: now);
      expect(cachedJunk(idx, root)!.any((g) => g.title == junkApkGroupTitle), isTrue); // a limpeza segue mostrando

      final shares = of(insights, RecKind.messengers).breakdown;
      expect(
        [for (final s in shares) (s.label, s.size, s.sent)],
        [('WhatsApp Images', 100, 30), ('WhatsApp Video', 90, 0), ('Telegram Documents', 40, 0)],
      );
    });

    test('só resumos saem do isolate; listas completas e o total com extras ficam lá', () {
      final idx = scanIndexSync(root);
      final insights = computeInsights(idx, root, now: now);
      for (final r in insights.recommendations) {
        expect(r.items, isEmpty);
        expect(r.preview.length, lessThanOrEqualTo(3));
      }
      final m = of(insights, RecKind.messengers);
      expect(m.preview.map((i) => i.size), [90, 70, 40]);
      final full = insightList(idx, root, RecKind.messengers);
      expect((full.length, full.fold<int>(0, (s, i) => s + i.size)), (m.count, m.size));
      expect(filesUnder(idx, p('Telegram')).single.name, 'd.pdf');

      // Extra já contado (o vídeo grande) não soma de novo; um de fora soma.
      final video = AnalysisItem(path: p('Movies/grande.mp4'), size: 120 * mb);
      final outside = AnalysisItem(path: p('Lixeira/z.bin'), size: 7);
      expect(freeableWith(idx, root, [video, outside]), insights.freeable + 7);

      final newer = scanIndexSync(root); // outra geração: a lista é refeita, o total não existe mais
      expect(freeableWith(newer, root, const []), isNull);
      expect(insightList(newer, root, RecKind.large).length, 1);
    });

    test('o total a liberar não conta o mesmo arquivo duas vezes nem estimativas', () {
      final insights = computeInsights(scanIndexSync(root), root, now: now);
      // O vídeo grande e antigo está em três cards; os duplicados (estimativa) ficam de fora.
      expect(insights.freeable, 120 * mb + 300 + 50 + 230 + 25);
      final shown = ranked(insights.recommendations);
      expect(shown.first.size, 120 * mb);
      expect(shown.every((r) => r.size > 0), isTrue);
    });
  });

  test('pasta inteira cobre os arquivos dentro dela', () {
    final dir = joinPath(joinPath('raiz', 'Android'), 'pkg');
    final recs = [
      Recommendation(RecKind.junk, [AnalysisItem(path: dir, size: 500, isDir: true)]),
      Recommendation(RecKind.large, [
        AnalysisItem(path: joinPath(dir, 'f.bin'), size: 400),
        AnalysisItem(path: joinPath('raiz', 'x.bin'), size: 100),
      ]),
      Recommendation(RecKind.oldFiles, [AnalysisItem(path: joinPath('raiz', 'x.bin'), size: 100)]),
    ];
    expect(freeableBytes(recs), 600);
  });

  test('barra por categoria: código vai para Outros e sistema nunca é negativo', () {
    final kinds = {FileKind.image: 100, FileKind.code: 5, FileKind.other: 10, FileKind.video: 0};
    expect(usageBreakdown(kinds, used: 1000), [(FileKind.image, 100), (FileKind.other, 15), (null, 885)]);
    expect(usageBreakdown(kinds, used: 50), [(FileKind.image, 100), (FileKind.other, 15)]);
    expect(usageBreakdown(kinds), [(FileKind.image, 100), (FileKind.other, 15)]);
  });

  group('histórico', () {
    StorageSnapshot snap(DateTime d, int used, [Map<String, int> folders = const {}]) =>
        StorageSnapshot(date: d, used: used, total: 1000, folders: folders);

    test('uma foto por dia (a última vale) e no máximo um ano', () {
      final d = DateTime(2026, 12, 12, 9);
      var h = <StorageSnapshot>[];
      h = appendSnapshot(h, snap(d.subtract(const Duration(days: 400)), 1));
      h = appendSnapshot(h, snap(d.subtract(const Duration(days: 2)), 2));
      h = appendSnapshot(h, snap(d, 3));
      h = appendSnapshot(h, snap(d.add(const Duration(hours: 5)), 4));
      expect([for (final s in h) s.used], [2, 4]);
    });

    test('JSON de ida e volta', () {
      final s = StorageSnapshot(
        date: DateTime(2026, 1, 2),
        used: 5,
        total: 9,
        kinds: {FileKind.video: 3},
        folders: {'DCIM/Camera': 2},
      );
      final back = StorageSnapshot.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect((back.date, back.used, back.total), (s.date, 5, 9));
      expect(back.kinds, s.kinds);
      expect(back.folders, s.folders);
    });

    test('crescimento em 30 dias e a pasta que mais cresceu', () {
      final now = DateTime(2026, 12, 12);
      final h = [
        snap(now.subtract(const Duration(days: 60)), 100, {'A': 10}),
        snap(now.subtract(const Duration(days: 20)), 500, {'A': 50, 'B': 100, 'C': 5}),
        snap(now.subtract(const Duration(days: 5)), 600, {'A': 60}),
        snap(now, 800, {'A': 70, 'B': 250, 'Nova': 999}),
      ];
      final g = growthOver(h, now: now)!;
      expect((g.delta, g.folder, g.folderDelta), (300, 'B', 150)); // "Nova" não tem base para comparar
      expect(growthOver(h.sublist(3), now: now), isNull);
      expect(growthOver([h.first, h.last], now: now), isNull); // nada dentro da janela além de hoje
    });
  });
}
