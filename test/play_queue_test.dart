import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/play_queue.dart';

void main() {
  final q = PlayQueue(['a', 'b', 'c'], 1);

  test('repeat off/all/one decide the next and previous track', () {
    expect(q.nextIndex(), 2);
    expect(q.jump(2).nextIndex(), isNull);
    expect(q.jump(0).previousIndex(), isNull);
    final all = q.cycleRepeat();
    expect(all.repeat, LoopMode.all);
    expect(all.jump(2).nextIndex(), 0);
    expect(all.jump(0).previousIndex(), 2);
    final one = all.cycleRepeat();
    expect(one.repeat, LoopMode.one);
    expect(one.nextIndex(auto: true), 1);
    expect(one.nextIndex(), 2); // "Próxima" manual ainda avança
    expect(one.cycleRepeat().repeat, LoopMode.off);
  });

  test('shuffle keeps the current track first and visits every track once', () {
    final s = PlayQueue(List.generate(10, (i) => '$i'), 4).withShuffle(true, random: Random(1));
    expect(s.order.first, 4);
    expect(s.order.toSet(), Set.of(List.generate(10, (i) => i)));
    var cur = s;
    final seen = [cur.index];
    for (int? n = cur.nextIndex(); n != null; n = cur.nextIndex()) {
      cur = cur.jump(n);
      seen.add(n);
    }
    expect(seen, s.order);
    expect(s.withShuffle(false).order, List.generate(10, (i) => i));
  });

  test('remove and move keep the current track', () {
    expect(q.removeAt(0).current, 'b');
    expect(q.removeAt(1).current, 'c'); // removeu a atual: assume a seguinte
    expect(PlayQueue(['a'], 0).removeAt(0).items, isEmpty);
    final m = q.move(0, 2); // a vai para o fim
    expect(m.items, ['b', 'c', 'a']);
    expect(m.current, 'b');
    final m2 = q.move(1, 0);
    expect(m2.items, ['b', 'a', 'c']);
    expect(m2.current, 'b');
    expect(q.addAll(['d']).items, ['a', 'b', 'c', 'd']);
  });

  test('playlists decode tolerantly and persist as JSON', () async {
    expect(
      decodePlaylists([
        {
          'name': 'Rock',
          'paths': ['/x.mp3', 3],
        },
        {'name': ''},
        'lixo',
      ]).map((p) => '${p.name}=${p.paths}'),
      ['Rock=[/x.mp3]'],
    );
    expect(decodePlaylists({'a': 1}), isEmpty);

    final dir = await Directory.systemTemp.createTemp('pl');
    addTearDown(() => dir.delete(recursive: true));
    final store = PlaylistStore('${dir.path}/playlists.json');
    expect(await store.load(), isEmpty);
    await store.addTo('Rock', ['/a.mp3']);
    await store.addTo('Rock', ['/a.mp3', '/b.mp3']);
    await store.addTo('Jazz', ['/c.mp3']);
    await store.rename('Rock', 'Rock nacional');
    await store.delete('Jazz');
    final all = await store.load();
    expect(all.map((p) => '${p.name}=${p.paths}'), ['Rock nacional=[/a.mp3, /b.mp3]']);
  });
}
