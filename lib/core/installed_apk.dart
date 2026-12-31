import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';

import 'file_kinds.dart' show extensionOf;
import 'fs.dart';

const _channel = MethodChannel('nexa/apps');
const _askFor = Duration(days: 1); // depois disso, a pergunta já não faz sentido
const _most = 12; // abrir um .apk para ler o nome custa caro

/// Um .apk cujo app está instalado, nesta mesma versão. [installed]: quando o Android o instalou ou atualizou.
typedef InstalledApk = ({String path, String label, int size, DateTime installed});

/// Instalados por dentro do Nexa, em qualquer pasta.
final installedHere = <String>{};

/// O que a pessoa mandou manter. Instalar de novo pergunta de novo.
String apkKey(InstalledApk a) => '${a.installed.millisecondsSinceEpoch}|${a.path}';

/// Os instaladores que acabaram de cumprir o papel e continuam no aparelho: os soltos em [dir] e os que foram abertos
/// pelo Nexa. O instalado há mais tempo que [_askFor] fica de fora.
Future<List<InstalledApk>> leftoverApks(String dir, {List<String> hidden = const [], DateTime? now}) async {
  final here = installedHere.toList();
  final files = await Isolate.run(() {
    final all = <String, (int, DateTime)>{};
    void add(File f) {
      final st = f.statSync();
      if (st.type == FileSystemEntityType.file) all[f.path] = (st.size, st.modified);
    }

    here.map(File.new).forEach(add);
    try {
      for (final e in Directory(dir).listSync(followLinks: false)) {
        if (e is File && extensionOf(e.path) == 'apk') add(e);
      }
    } on FileSystemException {
      // sem a pasta de downloads
    }
    final list = all.entries.toList()..sort((a, b) => b.value.$2.compareTo(a.value.$2));
    return {for (final e in list.take(_most)) e.key: e.value.$1};
  });
  files.removeWhere((p, _) => hidden.any((h) => isWithin(h, p)));
  if (files.isEmpty) return const [];
  final found = await _channel.invokeListMethod<Map<Object?, Object?>>('installedFrom', {'paths': files.keys.toList()});
  final limit = (now ?? DateTime.now()).subtract(_askFor);
  return [
    for (final m in found ?? const <Map<Object?, Object?>>[])
      if (DateTime.fromMillisecondsSinceEpoch((m['updated']! as num).toInt()) case final at when at.isAfter(limit))
        (path: m['path']! as String, label: m['label']! as String, size: files[m['path']]!, installed: at),
  ]..sort((a, b) => b.installed.compareTo(a.installed));
}
