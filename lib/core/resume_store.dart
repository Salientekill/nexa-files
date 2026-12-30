import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

import 'fs.dart';
import 'moved_paths.dart';

const _maxEntries = 300;

/// Regra pura (testável): guarda a posição só se estiver no meio do vídeo.
/// Perto do início ou do fim, esquece (o próximo play começa do zero). Mais recente fica por último.
Map<String, int> updateResume(Map<String, int> current, String path, Duration pos, Duration total) {
  final next = Map<String, int>.of(current)..remove(path);
  final inMiddle = pos > const Duration(seconds: 10) && total - pos > const Duration(seconds: 15);
  if (inMiddle) next[path] = pos.inMilliseconds;
  while (next.length > _maxEntries) {
    next.remove(next.keys.first);
  }
  return next;
}

/// "Continuar de onde parou" dos vídeos, salvo em JSON no armazenamento do app.
class ResumeStore {
  static Map<String, int>? _cache;
  static Map<String, int> _totals = {}; // duração de cada vídeo, para a barra de "já assistido"

  static Future<File> _file() async =>
      File(joinPath((await getApplicationSupportDirectory()).path, 'video_positions.json'));

  static Future<Map<String, int>> _load() async {
    if (_cache != null) return _cache!;
    try {
      final j = jsonDecode(await (await _file()).readAsString()) as Map<String, dynamic>;
      // Formato antigo: só posições; o novo guarda também as durações em "_totals".
      final totals = j.remove('_totals');
      if (totals is Map) _totals = totals.map((k, v) => MapEntry(k as String, (v as num).toInt()));
      _cache = j.map((k, v) => MapEntry(k, (v as num).toInt()));
    } on Object {
      _cache = {}; // primeiro uso ou arquivo danificado: começa vazio
    }
    return _cache!;
  }

  /// Carrega antes de desenhar listas, para [progress] responder na hora.
  static Future<void> preload() => _load();

  /// Fração assistida (0..1) de um vídeo começado e não terminado, ou null.
  static double? progress(String path) {
    final pos = _cache?[path], total = _totals[path];
    if (pos == null || total == null || total <= 0) return null;
    return (pos / total).clamp(0, 1);
  }

  static Future<Duration?> get(String path) async {
    final ms = (await _load())[path];
    return ms == null ? null : Duration(milliseconds: ms);
  }

  static Future<void> save(String path, Duration pos, Duration total) async {
    _cache = updateResume(await _load(), path, pos, total);
    _totals = {for (final k in _cache!.keys) k: ?_totals[k], path: total.inMilliseconds};
    await _write();
  }

  /// Vídeos renomeados ou movidos: a posição vai junto.
  static Future<void> moved(Map<String, String> moves) async {
    final next = movedKeys(await _load(), moves);
    if (next == null) return;
    _cache = next;
    _totals = movedKeys(_totals, moves) ?? _totals;
    await _write();
  }

  /// Esquece todas as posições salvas. Devolve quantos vídeos tinham posição.
  static Future<int> clear() async {
    final count = (await _load()).length;
    _cache = {};
    _totals = {};
    await _write();
    return count;
  }

  static Future<void> _write() async {
    try {
      await (await _file()).writeAsString(jsonEncode({..._cache!, '_totals': _totals}));
    } on FileSystemException {
      // Sem onde salvar: o player continua funcionando, só não lembra a posição.
    }
  }
}

/// Vídeos já abertos, para a marca "NOVO" (como no MX Player). Só conta o que chegou depois do primeiro
/// uso: ao atualizar o app, os vídeos que já estavam no aparelho não aparecem todos como novos.
class VideoSeen {
  static DateTime? _since;
  static Set<String> _seen = {};

  static Future<File> _file() async => File(joinPath((await getApplicationSupportDirectory()).path, 'video_seen.json'));

  static Future<void> preload() async {
    if (_since != null) return;
    try {
      final j = jsonDecode(await (await _file()).readAsString()) as Map<String, dynamic>;
      _seen = {...(j['seen'] as List).cast<String>()};
      _since = DateTime.fromMillisecondsSinceEpoch((j['since'] as num).toInt());
    } on Object {
      _since = DateTime.now(); // primeiro uso (ou arquivo danificado): só o que chegar daqui em diante é novo
      await _write();
    }
  }

  /// Chegou depois do primeiro uso e nunca foi aberto. false enquanto não carregou.
  static bool isNew(String path, DateTime modified) =>
      _since != null && modified.isAfter(_since!) && !_seen.contains(path);

  static Future<void> moved(Map<String, String> moves) async {
    if (_since == null) return; // ainda não usado nesta sessão: no pior caso a marca NOVO volta
    final now = [..._seen], next = movedPaths(now, moves);
    if (identical(now, next)) return;
    _seen = {...next};
    await _write();
  }

  static Future<void> markSeen(String path) async {
    await preload();
    if (!_seen.add(path)) return;
    if (_seen.length > 3000) _seen = {..._seen.skip(_seen.length - 3000)}; // os mais antigos saem primeiro
    await _write();
  }

  static Future<void> _write() async {
    try {
      await (await _file()).writeAsString(
        jsonEncode({
          'since': _since!.millisecondsSinceEpoch,
          'seen': [..._seen],
        }),
      );
    } on FileSystemException {
      // Sem onde salvar: a marca só não some depois de reabrir o app.
    }
  }
}

/// Faixa de áudio e legenda que a pessoa escolheu em cada vídeo: [áudio, legenda].
class TrackStore {
  static Map<String, List<int>>? _cache;

  static Future<File> _file() async =>
      File(joinPath((await getApplicationSupportDirectory()).path, 'video_tracks.json'));

  static Future<Map<String, List<int>>> _load() async {
    if (_cache != null) return _cache!;
    try {
      final j = jsonDecode(await (await _file()).readAsString()) as Map<String, dynamic>;
      _cache = j.map((k, v) => MapEntry(k, [for (final n in v as List) (n as num).toInt()]));
    } on Object {
      _cache = {}; // primeiro uso ou arquivo danificado
    }
    return _cache!;
  }

  static Future<List<int>?> get(String path) async => (await _load())[path];

  static Future<void> save(String path, int audio, int subtitle) async {
    final next = Map.of(await _load())
      ..remove(path)
      ..[path] = [audio, subtitle]; // mais recente por último
    while (next.length > _maxEntries) {
      next.remove(next.keys.first);
    }
    await _write(next);
  }

  static Future<void> moved(Map<String, String> moves) async {
    if (movedKeys(await _load(), moves) case final next?) await _write(next);
  }

  static Future<void> _write(Map<String, List<int>> next) async {
    _cache = next;
    try {
      await (await _file()).writeAsString(jsonEncode(next));
    } on FileSystemException {
      // Sem onde salvar: só não lembra a escolha.
    }
  }
}

/// Legenda importada em cada vídeo. O arquivo original vale enquanto existir (a pessoa pode corrigi-lo); uma cópia no
/// app garante a legenda se ele for apagado ou mudar de lugar.
class SubtitleStore {
  static Map<String, List<String>>? _cache; // vídeo -> [original, cópia]

  static Future<String> _dir() async => joinPath((await getApplicationSupportDirectory()).path, 'legendas');
  static Future<File> _file() async => File(joinPath(await _dir(), 'lista.json'));

  static Future<Map<String, List<String>>> _load() async {
    if (_cache != null) return _cache!;
    try {
      final j = jsonDecode(await (await _file()).readAsString()) as Map<String, dynamic>;
      _cache = {
        for (final MapEntry(:key, :value) in j.entries)
          if (value case [final String original, final String copy]) key: [original, copy],
      };
    } on Object {
      _cache = {}; // primeiro uso ou arquivo danificado
    }
    return _cache!;
  }

  /// O arquivo a ler e o nome a mostrar, ou null.
  static Future<(File, String)?> get(String video) async {
    final e = (await _load())[video];
    if (e == null) return null;
    for (final path in e) {
      if (await File(path).exists()) return (File(path), baseName(e.first));
    }
    return null;
  }

  static Future<void> save(String video, String subtitle) async {
    final next = Map.of(await _load()), old = next.remove(video);
    final dot = subtitle.lastIndexOf('.');
    final copy = joinPath(await _dir(), '${DateTime.now().microsecondsSinceEpoch}${subtitle.substring(dot)}');
    try {
      await Directory(await _dir()).create(recursive: true);
      await File(subtitle).copy(copy);
    } on FileSystemException {
      // Sem espaço para a cópia: fica só o original.
    }
    next[video] = [subtitle, copy];
    final gone = [?old];
    while (next.length > _maxEntries) {
      gone.add(next.remove(next.keys.first)!);
    }
    await _write(next);
    for (final e in gone) {
      await File(e.last).delete().then<void>((_) {}, onError: (_) {});
    }
  }

  static Future<void> moved(Map<String, String> moves) async {
    final now = await _load();
    final next = {
      for (final MapEntry(:key, :value) in now.entries)
        movedPath(key, moves): [movedPath(value.first, moves), value.last],
    };
    if (jsonEncode(next) != jsonEncode(now)) await _write(next);
  }

  static Future<void> _write(Map<String, List<String>> next) async {
    _cache = next;
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(next));
    } on FileSystemException {
      // Sem onde salvar: só não lembra.
    }
  }

  @visibleForTesting
  static void forgetCache() => _cache = null;
}
