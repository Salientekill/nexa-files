import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'fs.dart';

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
    _cache = next;
    try {
      await (await _file()).writeAsString(jsonEncode(next));
    } on FileSystemException {
      // Sem onde salvar: só não lembra a escolha.
    }
  }
}
