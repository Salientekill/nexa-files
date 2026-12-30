import 'dart:io';
import 'dart:isolate';

import 'fs.dart';
import 'organize.dart' show looseEntries;

const arrivalFor = Duration(days: 1);

/// O arquivo mais novo solto na pasta de downloads, se chegou há menos de um dia. Fica de fora o que ainda está
/// baixando e o que a pessoa ocultou.
Future<FsEntry?> latestArrival(String dir, {List<String> hidden = const [], DateTime? now}) => Isolate.run(() {
  final at = now ?? DateTime.now(), limit = at.subtract(arrivalFor);
  FsEntry? best;
  try {
    for (final (f, st) in looseEntries(dir, hidden)) {
      if (st.modified.isBefore(limit) || (best != null && !st.modified.isAfter(best.modified))) continue;
      best = FsEntry(path: f.path, isDir: false, size: st.size, modified: st.modified);
    }
  } on FileSystemException {
    // sem a pasta (ou sem acesso a ela), não há o que mostrar
  }
  return best;
});

/// O que a pessoa dispensou: o mesmo arquivo não volta, mas uma versão nova dele sim.
String arrivalKey(FsEntry e) => '${e.modified.millisecondsSinceEpoch}|${e.path}';
