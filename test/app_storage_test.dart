import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_storage.dart';

Map<String, Object?> _m(String pkg, {int app = 0, int data = 0, int cache = 0, bool system = false}) => {
  'package': pkg,
  'label': pkg.toUpperCase(),
  'system': system,
  'app': app,
  'data': data,
  'cache': cache,
};

void main() {
  test('fromMap tira o cache de dados (o Android soma os dois) e total soma as três partes', () {
    final a = AppStorageInfo.fromMap(_m('a', app: 100, data: 50, cache: 20));
    expect((a.app, a.data, a.cache, a.total, a.label), (100, 30, 20, 150, 'A'));
    expect(a.externalCache, isNull);
    // dados menores que o cache (leitura inconsistente) não ficam negativos
    expect(AppStorageInfo.fromMap(_m('b', data: 5, cache: 9)).data, 0);
  });

  test('parseAppStorage: lista, sem permissão e vazio', () {
    final list = parseAppStorage({
      'apps': [
        _m('x', app: 1),
        {..._m('y', app: 2), 'externalCache': 7},
      ],
    });
    expect(list.map((a) => a.package), ['x', 'y']);
    expect(list.last.externalCache, 7);
    expect(() => parseAppStorage({'denied': true}), throwsA(isA<AppStorageDenied>()));
    expect(parseAppStorage({'unsupported': true}), isEmpty);
  });

  test('sortAppStorage ordena sem mexer na original', () {
    final apps = parseAppStorage({
      'apps': [
        _m('b', app: 10, data: 100, cache: 1),
        _m('a', app: 500, data: 0, cache: 0),
        _m('c', app: 1, data: 10, cache: 50),
      ],
    });
    List<String> by(AppStorageSort s) => sortAppStorage(apps, s).map((a) => a.package).toList();
    expect(by(AppStorageSort.total), ['a', 'b', 'c']);
    expect(by(AppStorageSort.data), ['b', 'a', 'c']);
    expect(by(AppStorageSort.cache), ['c', 'b', 'a']);
    expect(by(AppStorageSort.name), ['a', 'b', 'c']);
    expect(apps.map((a) => a.package), ['b', 'a', 'c']);
  });

  test('summarizeAppStorage: total geral e os 3 maiores', () {
    final apps = [for (var i = 1; i <= 5; i++) AppStorageInfo.fromMap(_m('p$i', app: i * 10))];
    final s = summarizeAppStorage(apps);
    expect(s.total, 150);
    expect(s.top.map((a) => a.package), ['p5', 'p4', 'p3']);
  });
}
