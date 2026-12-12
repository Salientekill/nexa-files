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

  static Future<File> _file() async =>
      File(joinPath((await getApplicationSupportDirectory()).path, 'video_positions.json'));

  static Future<Map<String, int>> _load() async {
    if (_cache != null) return _cache!;
    try {
      final j = jsonDecode(await (await _file()).readAsString()) as Map<String, dynamic>;
      _cache = j.map((k, v) => MapEntry(k, v as int));
    } on Object {
      _cache = {}; // primeiro uso ou arquivo danificado: começa vazio
    }
    return _cache!;
  }

  static Future<Duration?> get(String path) async {
    final ms = (await _load())[path];
    return ms == null ? null : Duration(milliseconds: ms);
  }

  static Future<void> save(String path, Duration pos, Duration total) async {
    _cache = updateResume(await _load(), path, pos, total);
    try {
      await (await _file()).writeAsString(jsonEncode(_cache));
    } on FileSystemException {
      // Sem onde salvar: o player continua funcionando, só não lembra a posição.
    }
  }
}
