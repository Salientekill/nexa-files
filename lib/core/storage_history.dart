import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'file_kinds.dart';
import 'fs.dart';
import 'index_isolate.dart';
import 'platform_bridge.dart';
import 'storage_index.dart';

// Histórico do espaço usado: uma foto por dia (a última do dia vale), até um ano, por volume.

const historyMaxDays = 365;
const historyTopFolders = 10;

class StorageSnapshot {
  const StorageSnapshot({
    required this.date,
    required this.used,
    required this.total,
    this.kinds = const {},
    this.folders = const {},
  });

  final DateTime date;
  final int used;
  final int total;
  final Map<FileKind, int> kinds;
  final Map<String, int> folders; // as maiores pastas (até 2 níveis abaixo da raiz) -> bytes

  Map<String, Object> toJson() => {
    'd': date.millisecondsSinceEpoch,
    'u': used,
    't': total,
    'k': {for (final e in kinds.entries) e.key.name: e.value},
    'f': folders,
  };

  static StorageSnapshot fromJson(Map<String, dynamic> j) => StorageSnapshot(
    date: DateTime.fromMillisecondsSinceEpoch((j['d'] as num).toInt()),
    used: (j['u'] as num).toInt(),
    total: (j['t'] as num).toInt(),
    kinds: {
      for (final e in (j['k'] as Map? ?? const {}).entries)
        ?FileKind.values.asNameMap()[e.key]: (e.value as num).toInt(),
    },
    folders: {for (final e in (j['f'] as Map? ?? const {}).entries) e.key as String: (e.value as num).toInt()},
  );
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Nova lista com [s] no fim: substitui a foto do mesmo dia e guarda só os últimos [historyMaxDays] dias.
List<StorageSnapshot> appendSnapshot(List<StorageSnapshot> history, StorageSnapshot s) {
  final cutoff = s.date.subtract(const Duration(days: historyMaxDays));
  return [
    for (final h in history)
      if (!_sameDay(h.date, s.date) && h.date.isAfter(cutoff) && h.date.isBefore(s.date)) h,
    s,
  ];
}

/// As maiores pastas (até 2 níveis abaixo da raiz) -> bytes. Roda no isolate do índice.
Map<String, int> historyFolders(StorageIndex idx) {
  final folders = <String, int>{};
  for (final a in idx.tree.dirs) {
    folders[a.name] = a.size;
    for (final b in a.dirs) {
      folders['${a.name}/${b.name}'] = b.size;
    }
  }
  final top = folders.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return Map.fromEntries(top.take(historyTopFolders));
}

/// Foto do índice de um volume: uso real do volume, bytes por tipo e as maiores pastas.
StorageSnapshot snapshotOf(IndexInfo info, StorageVolume volume, {DateTime? now}) => StorageSnapshot(
  date: now ?? DateTime.now(),
  used: volume.used,
  total: volume.total,
  kinds: info.summary.kinds,
  folders: info.folders,
);

/// Quanto o uso mudou em [days] dias e a pasta que mais cresceu (só pastas presentes nas duas fotos).
typedef Growth = ({int delta, String? folder, int folderDelta});

Growth? growthOver(List<StorageSnapshot> history, {int days = 30, DateTime? now}) {
  if (history.length < 2) return null;
  final last = history.last;
  final from = (now ?? last.date).subtract(Duration(days: days));
  final base = history.firstWhere((h) => !h.date.isBefore(from), orElse: () => last);
  if (identical(base, last)) return null;
  String? folder;
  var best = 0;
  for (final MapEntry(key: path, value: size) in last.folders.entries) {
    final before = base.folders[path];
    if (before != null && size - before > best) {
      best = size - before;
      folder = path;
    }
  }
  return (delta: last.used - base.used, folder: folder, folderDelta: best);
}

/// Histórico salvo em JSON no diretório do app: {raiz do volume: [fotos]}.
class StorageHistory extends ChangeNotifier {
  StorageHistory();

  static final instance = StorageHistory();

  String? dir;
  Map<String, List<StorageSnapshot>> _byRoot = {};
  Future<void>? _loading;

  File? get _file => dir == null ? null : File(joinPath(dir!, 'storage_history.json'));

  List<StorageSnapshot> of(String root) => _byRoot[root] ?? const [];

  Future<void> load() => _loading ??= () async {
    final f = _file;
    if (f == null || !await f.exists()) return;
    try {
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      _byRoot = {
        for (final e in j.entries)
          e.key: [for (final s in e.value as List) StorageSnapshot.fromJson(s as Map<String, dynamic>)],
      };
      notifyListeners();
    } on Object catch (e) {
      debugPrint('Histórico ilegível, recomeçando: $e'); // corrompido: o próximo registro o substitui
    }
  }();

  /// Registra o índice recém-atualizado, se ele for de um volume inteiro.
  Future<void> record(IndexInfo idx, List<StorageVolume> volumes) async {
    final volume = volumes.where((v) => v.path == idx.root && v.total > 0).firstOrNull;
    if (volume == null) return;
    await load();
    _byRoot = {..._byRoot, idx.root: appendSnapshot(of(idx.root), snapshotOf(idx, volume))};
    notifyListeners();
    final f = _file;
    if (f == null) return;
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        for (final e in _byRoot.entries) e.key: [for (final s in e.value) s.toJson()],
      }),
      flush: true,
    );
    await tmp.rename(f.path);
  }
}
