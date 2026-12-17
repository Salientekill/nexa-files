import 'dart:io';

import 'fs.dart';

/// Pasta a abrir quando o app é chamado com um caminho (`nexa_files C:\Users\eu\Downloads`, "Abrir com",
/// atalho do Explorador, `.desktop` com %f). Um arquivo abre a pasta dele. Opções (`-x`, `--x`) e caminhos que não
/// existem são ignorados; null = abrir normalmente.
String? folderFromArgs(List<String> args) {
  for (final a in args) {
    if (a.isEmpty || a.startsWith('-')) continue;
    try {
      switch (FileSystemEntity.typeSync(a)) {
        case FileSystemEntityType.directory:
          return Directory(a).resolveSymbolicLinksSync();
        case FileSystemEntityType.file:
          return parentOf(File(a).resolveSymbolicLinksSync());
        default:
          continue;
      }
    } on FileSystemException {
      continue;
    }
  }
  return null;
}
