import 'dart:io';

import 'package:flutter/services.dart';
import 'package:nexa_files/core/fs.dart';

/// SAF de mentira: os ids "primary:Android/data/..." viram arquivos em [root]. Imita o Android onde importa:
/// criar com um nome que já existe vira "nome (1)" sem avisar (DocumentsContract.createDocument).
class FakeSaf {
  FakeSaf(this.root);
  final String root;
  final calls = <String>[];

  String _file(Object? doc) => '$root/${(doc as String).split(':').last}';

  String _free(String parent, String name) {
    var path = '$parent/$name';
    for (var i = 1; FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound; i++) {
      path = '$parent/$name ($i)';
    }
    return path;
  }

  String _id(String file) => 'primary:${file.substring(root.length + 1)}';

  Map<String, Object?>? _stat(String file) {
    final st = FileStat.statSync(file);
    if (st.type == FileSystemEntityType.notFound) return null;
    return {
      'name': baseName(file),
      'dir': st.type == FileSystemEntityType.directory,
      'size': st.size,
      'modified': st.modified.millisecondsSinceEpoch,
    };
  }

  Future<Object?> handle(MethodCall call) async {
    final a = (call.arguments as Map?) ?? const {};
    calls.add(call.method);
    switch (call.method) {
      case 'stat':
        return _stat(_file(a['doc']));
      case 'list':
        return [for (final e in Directory(_file(a['doc'])).listSync()) _stat(e.path)];
      case 'read':
        final f = File(_file(a['doc'])).openSync();
        try {
          f.setPositionSync(a['offset'] as int);
          return f.readSync(a['length'] as int);
        } finally {
          f.closeSync();
        }
      case 'create':
        final path = _free(_file(a['doc']), a['name'] as String);
        a['dir'] == true ? Directory(path).createSync() : File(path).createSync();
        return _id(path);
      case 'copyIn':
        final dest = _free(_file(a['doc']), a['name'] as String);
        final src = a['src'] as String;
        if (FileSystemEntity.isDirectorySync(src)) {
          Directory(dest).createSync();
          for (final f in Directory(src).listSync(recursive: true).whereType<File>()) {
            File('$dest/${f.path.substring(src.length + 1)}')
              ..createSync(recursive: true)
              ..writeAsBytesSync(f.readAsBytesSync());
          }
        } else {
          File(src).copySync(dest);
        }
        return 1;
      case 'delete':
        File(_file(a['doc'])).deleteSync();
        return null;
      case 'rename':
        final from = _file(a['doc']);
        final to = _free(parentOf(from), a['name'] as String);
        File(from).renameSync(to);
        return _id(to);
    }
    throw MissingPluginException(call.method);
  }
}
