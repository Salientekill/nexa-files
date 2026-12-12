import 'dart:io';

import 'package:crypto/crypto.dart';

class _Last implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest d) => value = d;
  @override
  void close() {}
}

/// MD5, SHA-1 e SHA-256 numa única leitura do arquivo (rode num Job: arquivos grandes demoram).
Future<Map<String, String>> fileChecksums(String path) async {
  final algos = {'MD5': md5, 'SHA-1': sha1, 'SHA-256': sha256};
  final outs = {for (final k in algos.keys) k: _Last()};
  final sinks = [for (final e in algos.entries) e.value.startChunkedConversion(outs[e.key]!)];
  await for (final chunk in File(path).openRead()) {
    for (final s in sinks) {
      s.add(chunk);
    }
  }
  for (final s in sinks) {
    s.close();
  }
  return {for (final e in outs.entries) e.key: e.value.value.toString()};
}

/// Confere um hash colado pelo usuário com os calculados (ignora maiúsculas e espaços).
String? matchChecksum(Map<String, String> sums, String pasted) {
  final p = pasted.trim().toLowerCase().replaceAll(RegExp(r'\s'), '');
  if (p.isEmpty) return null;
  for (final e in sums.entries) {
    if (e.value == p) return e.key;
  }
  return null;
}
