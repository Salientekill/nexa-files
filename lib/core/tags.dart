import 'dart:convert';
import 'dart:io';
import 'dart:math' show max;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart';
import 'analysis.dart' show AnalysisItem;
import 'fs.dart';
import 'moved_paths.dart';
import 'saf.dart' show safDocId;
import 'storage_index.dart';

/// Etiqueta colorida. Vale só dentro do Nexa: nada é escrito no arquivo.
@immutable
class Tag {
  const Tag(this.id, this.name, this.color);
  final int id;
  final String name;
  final int color; // 0xRRGGBB

  Map<String, Object> toJson() => {'id': id, 'n': name, 'c': color};
}

const tagColors = [0xF43F5E, 0xF97316, 0xF59E0B, 0x10B981, 0x14B8A6, 0x3B82F6, 0x8B5CF6, 0x64748B];
const tagNameMax = 30;

/// O que se sabe de um item etiquetado. Tamanho e data servem para reconhecê-lo se outro app o mudar de pasta.
typedef Tagged = ({List<int> tags, bool isDir, int size, int modified});

/// Etiquetas e o que cada uma marca. Fica num arquivo próprio (tags.json) e entra no backup das configurações.
class Tags extends ChangeNotifier {
  Tags._();
  static final instance = Tags._();

  List<Tag> _tags = const [];
  Map<String, Tagged> _items = const {};
  Set<String> _missing = const {}; // sumiram do lugar na última conferência: ficam guardados, mas não contam
  File? _file;
  Future<void> _saving = Future.value();

  /// Muda a cada alteração: entra na chave das consultas que dependem das etiquetas.
  int revision = 0;
  int _lastId = 0; // o número de uma etiqueta excluída não volta: o "Desfazer" ainda pode trazê-la

  List<Tag> get all => _tags;
  Map<String, Tagged> get items => _items;
  Tag? byId(int id) => _tags.where((t) => t.id == id).firstOrNull;

  /// Etiquetas de [path], na ordem da lista.
  List<Tag> of(String path) {
    final own = _items[path]?.tags;
    return own == null
        ? const []
        : [
            for (final t in _tags)
              if (own.contains(t.id)) t,
          ];
  }

  Set<String> pathsOf(int id) => {
    for (final e in _items.entries)
      if (e.value.tags.contains(id)) e.key,
  };

  int count(int id) => _items.entries.where((e) => e.value.tags.contains(id) && !_missing.contains(e.key)).length;

  // ---- Guardar ----

  Future<void> load() async {
    final file = _file = File(joinPath((await getApplicationSupportDirectory()).path, 'tags.json'));
    Object? saved;
    try {
      if (await file.exists()) saved = jsonDecode(await file.readAsString());
    } on Object catch (e) {
      debugPrint('Etiquetas ilegíveis: $e');
      await file.copy('${file.path}.bad').then((_) {}, onError: (_) {}); // a próxima gravação passaria por cima
    }
    if (saved == null || !_read(saved)) _tags = _starter();
    _lastId = _tags.fold(_lastId, (m, t) => max(m, t.id));
    notifyListeners();
  }

  /// As três que já vêm prontas, no idioma do app.
  static List<Tag> _starter() => [
    Tag(1, currentL10n.tagImportant, 0xF43F5E),
    Tag(2, currentL10n.tagWork, 0x3B82F6),
    Tag(3, currentL10n.tagPersonal, 0x10B981),
  ];

  bool _read(Object? json) {
    try {
      final j = (json! as Map).cast<String, Object?>();
      final tags = [
        for (final t in (j['tags']! as List).cast<Map<Object?, Object?>>())
          Tag((t['id']! as num).toInt(), '${t['n']}', (t['c']! as num).toInt() & 0xFFFFFF),
      ];
      final known = {for (final t in tags) t.id};
      _items = Map.unmodifiable({
        for (final MapEntry(:key, :value) in (j['items'] as Map? ?? const {}).entries)
          if ([
                for (final id in ((value as Map)['t'] as List).cast<num>())
                  if (known.contains(id.toInt())) id.toInt(),
              ]
              case final ids when ids.isNotEmpty)
            '$key': (
              tags: ids,
              isDir: value['d'] == true,
              size: (value['s'] as num? ?? 0).toInt(),
              modified: (value['m'] as num? ?? 0).toInt(),
            ),
      });
      _tags = List.unmodifiable(tags);
      _missing = const {};
      revision++;
      return true;
    } on Object catch (e) {
      debugPrint('Etiquetas ilegíveis: $e');
      return false;
    }
  }

  Map<String, Object> toJson() => {
    'tags': [for (final t in _tags) t.toJson()],
    'items': {
      for (final e in _items.entries)
        e.key: {
          't': e.value.tags,
          if (e.value.isDir) 'd': true else ...{'s': e.value.size, 'm': e.value.modified},
        },
    },
  };

  /// Restaura do backup das configurações; um backup antigo, sem etiquetas, não apaga as que existem.
  void restore(Object? json) {
    if (json != null && _read(json)) _changed();
  }

  void _changed() {
    revision++;
    notifyListeners();
    final file = _file;
    if (file == null) return;
    final data = toJson();
    _saving = _saving.then((_) => writeJsonAtomic(file.path, data)).catchError((Object e) {
      debugPrint('Falha ao salvar etiquetas: $e');
    });
  }

  @visibleForTesting
  Future<void> get saved => _saving;

  // ---- Etiquetas ----

  /// O nome serve? Devolve o problema, ou null. [except]: a própria etiqueta, ao editar.
  String? problem(String name, {int? except}) {
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return currentL10n.tagNameEmpty;
    return _tags.any((t) => t.id != except && t.name.toLowerCase() == n) ? currentL10n.tagNameTaken : null;
  }

  Tag create(String name, int color) {
    _lastId = _tags.fold(_lastId, (m, t) => max(m, t.id)) + 1;
    final tag = Tag(_lastId, name.trim(), color);
    _tags = List.unmodifiable([..._tags, tag]);
    _changed();
    return tag;
  }

  void edit(int id, String name, int color) {
    _tags = List.unmodifiable([for (final t in _tags) t.id == id ? Tag(id, name.trim(), color) : t]);
    _changed();
  }

  /// Exclui a etiqueta e devolve como desfazer. Os arquivos não mudam.
  VoidCallback remove(int id) {
    final at = _tags.indexWhere((t) => t.id == id), tag = _tags[at];
    final marked = {
      for (final e in _items.entries)
        if (e.value.tags.contains(id)) e.key: e.value,
    };
    _tags = List.unmodifiable(_tags.where((t) => t.id != id));
    _items = Map.unmodifiable({for (final e in _items.entries) e.key: ?_without(e.value, id)});
    _changed();
    // O que mudou depois de excluir continua valendo.
    return () {
      if (byId(id) != null) return;
      _tags = List.unmodifiable([..._tags]..insert(at.clamp(0, _tags.length), tag));
      _items = Map.unmodifiable({
        ..._items,
        for (final MapEntry(key: path, value: i) in marked.entries)
          path: (tags: [...?_items[path]?.tags, id], isDir: i.isDir, size: i.size, modified: i.modified),
      });
      _changed();
    };
  }

  void reorder(int from, int to) {
    final next = [..._tags];
    next.insert(to, next.removeAt(from));
    _tags = List.unmodifiable(next);
    _changed();
  }

  static Tagged? _without(Tagged i, int id) {
    final left = [
      for (final t in i.tags)
        if (t != id) t,
    ];
    return left.isEmpty ? null : (tags: left, isDir: i.isDir, size: i.size, modified: i.modified);
  }

  // ---- Itens ----

  /// Põe ([on] = true) ou tira cada etiqueta de [changes] em todos os [paths].
  Future<void> apply(Iterable<String> paths, Map<int, bool> changes) async {
    if (changes.isEmpty) return;
    final facts = <String, FsEntry?>{for (final p in paths) p: await statEntry(p)};
    final next = {..._items};
    for (final MapEntry(key: path, value: e) in facts.entries) {
      final old = next[path];
      final tags = {...?old?.tags};
      changes.forEach((id, on) => on ? tags.add(id) : tags.remove(id));
      if (tags.isEmpty) {
        next.remove(path);
      } else {
        next[path] = (
          tags: [...tags],
          isDir: e?.isDir ?? old?.isDir ?? false,
          size: e?.size ?? old?.size ?? 0,
          modified: e?.modified.millisecondsSinceEpoch ?? old?.modified ?? 0,
        );
      }
    }
    _items = Map.unmodifiable(next);
    _missing = _missing.difference(facts.keys.toSet());
    _changed();
  }

  /// Mudaram de lugar pelo Nexa: a etiqueta vai junto.
  void moved(Map<String, String> moves) {
    final next = movedKeys(_items, moves);
    if (next == null) return;
    _items = Map.unmodifiable(next);
    _changed();
  }

  /// Foi para a lixeira ([gone]) ou voltou dela: a contagem muda na hora; a etiqueta espera.
  void trashed(String path, {required bool gone}) {
    final inside = _items.keys.where((k) => isWithin(path, k)).toSet();
    final next = gone ? _missing.union(inside) : _missing.difference(inside);
    if (next.length == _missing.length) return;
    _missing = next;
    notifyListeners();
  }

  /// Apagado de vez da lixeira: esquece o que ainda estava esperando em [path].
  void purged(String path) => forget(_missing.where((k) => isWithin(path, k)).toList());

  /// Excluídos de vez (e o que havia dentro): um arquivo novo com o mesmo nome não deve herdar a etiqueta.
  void forget(Iterable<String> paths) {
    final gone = paths.toSet();
    if (gone.isEmpty || _items.isEmpty) return;
    final left = {
      for (final e in _items.entries)
        if (!gone.any((g) => isWithin(g, e.key))) e.key: e.value,
    };
    if (left.length == _items.length) return;
    _items = Map.unmodifiable(left);
    _changed();
  }

  /// O que a etiqueta [id] marca e está no lugar, com os dados de agora.
  Future<List<AnalysisItem>> list(int id) async {
    final out = <AnalysisItem>[], fresh = <String, FsEntry>{}, missing = {..._missing};
    for (final path in pathsOf(id)) {
      final e = await statEntry(path);
      if (e == null) {
        missing.add(path);
        continue;
      }
      missing.remove(path);
      out.add(AnalysisItem(path: path, size: e.isDir ? 0 : e.size, isDir: e.isDir, modified: e.modified));
      fresh[path] = e;
    }
    out.sort((a, b) => a.isDir != b.isDir ? (a.isDir ? -1 : 1) : a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    // Editado desde então: guarda o tamanho e a data novos, para reconhecê-lo depois.
    final edited = <String, Tagged>{
      for (final MapEntry(key: path, value: e) in fresh.entries)
        if (_items[path] case final old?
            when old.size != e.size || old.modified != e.modified.millisecondsSinceEpoch || old.isDir != e.isDir)
          path: (tags: old.tags, isDir: e.isDir, size: e.size, modified: e.modified.millisecondsSinceEpoch),
    };
    final moved = !setEquals(missing, _missing);
    _missing = missing;
    if (edited.isNotEmpty) {
      _items = Map.unmodifiable({..._items, ...edited});
      _changed();
    } else if (moved) {
      notifyListeners();
    }
    return out;
  }

  bool _checking = false;

  /// Confere o que sumiu do lugar e procura em [find] (o índice) um arquivo de mesmo nome, tamanho e data. Só religa
  /// se houver exatamente um: na dúvida, a etiqueta fica guardada no caminho antigo.
  /// [mounted]: raízes presentes (cartão fora não é arquivo sumido). [trashed]: caminhos na lixeira, que podem voltar.
  /// Devolve o que continua perdido, ou null se já havia uma conferência rodando.
  Future<Set<String>?> check({
    required List<String> mounted,
    required Future<Set<String>> Function() trashed,
    required Future<Map<String, List<String>>> Function(Map<String, Tagged> lost) find,
  }) async {
    if (_checking) return null;
    _checking = true;
    try {
      final missing = <String>{};
      for (final path in _items.keys.toList()) {
        // Em Android/data o app não enxerga o arquivo direto: não dá para dizer que sumiu.
        if (safDocId(path) == null && await FileSystemEntity.type(path) == FileSystemEntityType.notFound) {
          missing.add(path);
        }
      }
      var lost = {
        for (final p in missing)
          if (_items[p] case final i? when !i.isDir && i.modified > 0 && mounted.any((m) => isWithin(m, p))) p: i,
      };
      if (lost.isNotEmpty) {
        final inTrash = await trashed();
        lost = {
          for (final e in lost.entries)
            if (!inTrash.any((t) => isWithin(t, e.key))) e.key: e.value,
        };
      }
      final moves = <String, String>{};
      if (lost.isNotEmpty) {
        final found = await find(lost), taken = <String>{};
        for (final MapEntry(key: from, value: hits) in found.entries) {
          if (hits.length != 1 || _items.containsKey(hits.single) || !taken.add(hits.single)) continue;
          if (await statEntry(hits.single) != null) moves[from] = hits.single;
        }
      }
      missing.removeAll(moves.keys);
      final changed = !setEquals(missing, _missing);
      _missing = missing;
      moves.isNotEmpty ? moved(moves) : (changed ? notifyListeners() : null);
      return lost.keys.toSet().difference(moves.keys.toSet());
    } finally {
      _checking = false;
    }
  }

  @visibleForTesting
  void reset() {
    _tags = const [];
    _items = const {};
    _missing = const {};
    _file = null;
  }
}

/// Onde estão, no índice, arquivos com o nome, o tamanho e a data de cada item perdido. Roda no isolate do índice.
Map<String, List<String>> Function(StorageIndex) findLost(String root, Map<String, Tagged> lost) => (index) {
  final byName = <String, List<MapEntry<String, Tagged>>>{};
  for (final e in lost.entries) {
    (byName[baseName(e.key)] ??= []).add(e);
  }
  final out = {for (final p in lost.keys) p: <String>[]};
  for (final f in index.files(root)) {
    for (final e in byName[baseName(f.path)] ?? const <MapEntry<String, Tagged>>[]) {
      // FAT guarda a data de dois em dois segundos.
      final near = ((f.modified?.millisecondsSinceEpoch ?? 0) - e.value.modified).abs() <= 2000;
      if (f.size == e.value.size && near) out[e.key]!.add(f.path);
    }
  }
  return out;
};
