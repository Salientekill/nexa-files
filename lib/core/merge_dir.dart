import 'dart:io';

import 'content_hash.dart' show sameBytes;
import 'file_kinds.dart' show extensionOf;
import 'fs.dart';
import 'jobs.dart';

/// Devolve o conteúdo de [from] para dentro de [to], que já existe. Nada é trocado: o que falta volta para o lugar, o
/// que é igual byte a byte não se repete e o que tem o mesmo nome com outro conteúdo fica ao lado, como "nome (1)".
/// Devolve quantos itens não puderam voltar; eles continuam em [from]. Parar no meio não perde nada: é só chamar de novo.
int mergeDir(String from, String to, [Report? report]) {
  var failed = 0, done = 0;
  void merge(Directory source, String target) {
    for (final e in source.listSync(followLinks: false)) {
      final path = joinPath(target, baseName(e.path));
      try {
        final there = FileSystemEntity.typeSync(path, followLinks: false);
        if (there == FileSystemEntityType.notFound) {
          e.renameSync(path);
        } else if (e is Directory && there == FileSystemEntityType.directory) {
          merge(e, path);
          if (e.listSync(followLinks: false).isEmpty) e.deleteSync();
          continue;
        } else if (e is File && sameBytes(e.path, path)) {
          e.deleteSync();
        } else {
          e.renameSync(_beside(path, isDir: e is Directory));
        }
        report?.call(++done);
      } on FileSystemException {
        failed++;
      }
    }
  }

  merge(Directory(from), to);
  return failed;
}

String _beside(String path, {required bool isDir}) {
  final ext = isDir ? '' : extensionOf(path);
  final stem = ext.isEmpty ? path : path.substring(0, path.length - ext.length - 1);
  for (var i = 1; ; i++) {
    final other = '$stem ($i)${ext.isEmpty ? '' : path.substring(stem.length)}';
    if (FileSystemEntity.typeSync(other, followLinks: false) == FileSystemEntityType.notFound) return other;
  }
}

/// Apaga a pasta [path] com tudo o que há nela, contando os arquivos. Links saem sem tocar no destino. Parar no meio
/// deixa o que ainda não foi apagado.
void deleteDir(String path, [Report? report]) {
  var done = 0;
  FileSystemException? error;
  void clear(Directory dir) {
    for (final e in dir.listSync(followLinks: false)) {
      try {
        if (e is Directory) {
          clear(e);
        } else {
          e.deleteSync();
          report?.call(++done);
        }
      } on FileSystemException catch (err) {
        error ??= err; // apaga o resto; no fim diz o que segurou
      }
    }
    if (dir.listSync(followLinks: false).isEmpty) dir.deleteSync();
  }

  clear(Directory(path));
  if (error case final e?) throw e;
}
