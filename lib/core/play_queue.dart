import 'dart:math';

import 'fs.dart';

import 'package:path_provider/path_provider.dart';

import 'moved_paths.dart';

enum LoopMode { off, all, one }

/// Fila do player de música, imutável: cada edição devolve uma fila nova.
/// [order] é a ordem de reprodução (índices de [items]); sem aleatório, é 0..n-1.
class PlayQueue {
  PlayQueue(this.items, this.index, {this.repeat = LoopMode.off, this.shuffle = false, List<int>? order})
    : order = order ?? List.generate(items.length, (i) => i);

  final List<String> items;
  final int index;
  final LoopMode repeat;
  final bool shuffle;
  final List<int> order;

  String get current => items[index];
  int get _pos => order.indexOf(index);

  PlayQueue _copy({List<String>? items, int? index, LoopMode? repeat, bool? shuffle, List<int>? order}) => PlayQueue(
    items ?? this.items,
    index ?? this.index,
    repeat: repeat ?? this.repeat,
    shuffle: shuffle ?? this.shuffle,
    order: order ?? this.order,
  );

  /// Próxima faixa. [auto] = a atual terminou sozinha (aí "repetir uma" repete). null = fim da fila.
  int? nextIndex({bool auto = false}) {
    if (items.isEmpty) return null;
    if (auto && repeat == LoopMode.one) return index;
    final p = _pos + 1;
    if (p < order.length) return order[p];
    return repeat == LoopMode.off ? null : order.first;
  }

  int? previousIndex() {
    if (items.isEmpty) return null;
    final p = _pos - 1;
    if (p >= 0) return order[p];
    return repeat == LoopMode.off ? null : order.last;
  }

  PlayQueue jump(int i) => _copy(index: i);

  PlayQueue cycleRepeat() => _copy(repeat: LoopMode.values[(repeat.index + 1) % LoopMode.values.length]);

  /// Ligar o aleatório mantém a faixa atual primeiro e embaralha o resto.
  PlayQueue withShuffle(bool on, {Random? random}) =>
      _copy(shuffle: on, order: _orderFor(items.length, index, on, random));

  /// Remove o item [i]. Se era o atual, o atual passa a ser o que ocupou a posição (ou o último).
  PlayQueue removeAt(int i) {
    final next = [...items]..removeAt(i);
    final idx = next.isEmpty ? 0 : (i < index ? index - 1 : min(index, next.length - 1));
    return _copy(items: next, index: idx, order: _orderFor(next.length, idx, shuffle, null));
  }

  /// Move o item [from] para a posição final [target] (como o onReorderItem do ReorderableListView).
  PlayQueue move(int from, int target) {
    final next = [...items];
    final item = next.removeAt(from);
    next.insert(target, item);
    var idx = index;
    if (index == from) {
      idx = target;
    } else if (from < index && target >= index) {
      idx--;
    } else if (from > index && target <= index) {
      idx++;
    }
    return _copy(items: next, index: idx, order: _orderFor(next.length, idx, shuffle, null));
  }

  PlayQueue addAll(Iterable<String> paths) {
    final next = [...items, ...paths];
    return _copy(items: next, order: _orderFor(next.length, index, shuffle, null));
  }

  static List<int> _orderFor(int n, int current, bool shuffle, Random? random) {
    final all = List.generate(n, (i) => i);
    if (!shuffle || n == 0) return all;
    final rest = all..remove(current);
    rest.shuffle(random);
    return [current, ...rest];
  }
}

/// Playlist salva: nome e caminhos dos arquivos.
class Playlist {
  const Playlist(this.name, this.paths);
  final String name;
  final List<String> paths;

  Map<String, Object> toJson() => {'name': name, 'paths': paths};

  static Playlist? fromJson(Object? j) {
    if (j is! Map) return null;
    final name = j['name'];
    final paths = j['paths'];
    if (name is! String || name.trim().isEmpty || paths is! List) return null;
    return Playlist(name, [for (final p in paths) ?(p is String ? p : null)]);
  }
}

/// Decodifica o JSON salvo, ignorando entradas corrompidas.
List<Playlist> decodePlaylists(Object? json) => json is List ? [for (final j in json) ?Playlist.fromJson(j)] : const [];

/// As playlists do app.
Future<PlaylistStore> playlistStore() async =>
    PlaylistStore(joinPath((await getApplicationSupportDirectory()).path, 'playlists.json'));

/// Playlists em JSON na pasta de suporte do app. Cada operação lê, altera e grava (arquivo pequeno).
class PlaylistStore {
  PlaylistStore(this.path);
  final String path;

  Future<List<Playlist>> load() async => decodePlaylists(await readJsonOrNull(path));

  Future<List<Playlist>> _edit(List<Playlist> Function(List<Playlist>) change) async {
    final next = change(await load());
    await writeJsonAtomic(path, [for (final p in next) p.toJson()]);
    return next;
  }

  /// Cria (ou, se o nome existir, acrescenta a ela) com [paths].
  Future<List<Playlist>> addTo(String name, List<String> paths) => _edit(
    (all) => all.any((p) => p.name == name)
        ? [
            for (final p in all)
              p.name == name ? Playlist(p.name, [...p.paths, ...paths.where((x) => !p.paths.contains(x))]) : p,
          ]
        : [...all, Playlist(name, paths)],
  );

  Future<List<Playlist>> rename(String from, String to) =>
      _edit((all) => [for (final p in all) p.name == from ? Playlist(to, p.paths) : p]);

  /// Músicas renomeadas ou movidas continuam nas playlists.
  Future<void> moved(Map<String, String> moves) async {
    if (!(await load()).any((p) => p.paths.any((s) => movedPath(s, moves) != s))) return;
    await _edit((all) => [for (final p in all) Playlist(p.name, movedPaths(p.paths, moves))]);
  }

  Future<List<Playlist>> delete(String name) => _edit((all) => [...all.where((p) => p.name != name)]);
}
