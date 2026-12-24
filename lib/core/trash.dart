import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'fs.dart';
import 'tags.dart';
import 'platform_bridge.dart';
import '../l10n/l10n.dart';

export 'fs.dart' show trashFolderName;

class TrashItem {
  const TrashItem({
    required this.id,
    required this.trashRoot,
    required this.originalPath,
    required this.deletedAt,
    required this.isDir,
    required this.size,
  });

  final String id;
  final String trashRoot;
  final String originalPath;
  final DateTime deletedAt;
  final bool isDir;
  final int size;

  String get storedPath => joinPath(joinPath(trashRoot, 'files'), id);
  String get infoPath => joinPath(joinPath(trashRoot, 'info'), '$id.json');
  String get name => baseName(originalPath);
}

/// Lixeira guardada no mesmo volume do arquivo, para "excluir" ser só um rename (instantâneo).
/// No Windows a raiz do disco do sistema não é gravável sem admin, então ali usa a pasta do usuário.
class Trash {
  Trash(this.volumes, {String? home})
    : _home = home ?? Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '';

  final List<StorageVolume> volumes;
  final String _home;

  String trashRootFor(String path) {
    StorageVolume? best;
    for (final v in volumes) {
      if (isWithin(v.path, path) && (best == null || v.path.length > best.path.length)) best = v;
    }
    if (best == null) return joinPath(_home, trashFolderName);
    if (Platform.isWindows) {
      final systemDrive = '${Platform.environment['SystemDrive'] ?? 'C:'}\\';
      if (best.path.toLowerCase() == systemDrive.toLowerCase()) return joinPath(_home, trashFolderName);
    }
    return joinPath(best.path, trashFolderName);
  }

  Iterable<String> get _roots => {
    for (final v in volumes) trashRootFor(joinPath(v.path, 'x')),
    joinPath(_home, trashFolderName),
  };

  Future<TrashItem> moveToTrash(String path) async {
    final root = trashRootFor(path);
    if (isWithin(root, path)) throw FileSystemException(currentL10n.coreAlreadyInTrash, path);
    await Directory(joinPath(root, 'files')).create(recursive: true);
    await Directory(joinPath(root, 'info')).create(recursive: true);
    // Como no cofre: galerias e outros apps que varrem o armazenamento não mostram fotos/vídeos excluídos.
    if (Platform.isAndroid) await File(joinPath(root, '.nomedia')).create().catchError((_) => File(root));
    final type = await FileSystemEntity.type(path, followLinks: false);
    final (size, _) = await measure(path);
    final item = TrashItem(
      id: '${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(1 << 32).toRadixString(36)}',
      trashRoot: root,
      originalPath: path,
      deletedAt: DateTime.now(),
      isDir: type == FileSystemEntityType.directory,
      size: size,
    );
    // Grava o info antes de mover: se o rename falhar, só sobra um .json órfão (inofensivo).
    await File(item.infoPath).writeAsString(
      jsonEncode({
        'path': item.originalPath,
        'deletedAt': item.deletedAt.toIso8601String(),
        'isDir': item.isDir,
        'size': item.size,
      }),
      flush: true, // sem o .json o item some da lista (fica no disco, mas ninguém acha para restaurar)
    );
    try {
      await renameAny(path, item.storedPath);
    } on FileSystemException {
      await File(item.infoPath).delete().catchError((_) => File(item.infoPath));
      rethrow;
    }
    Tags.instance.trashed(path, gone: true);
    await scanMedia([path]);
    return item;
  }

  Future<List<TrashItem>> list() async {
    purgeLater().ignore();
    final items = <TrashItem>[];
    for (final root in _roots) {
      final info = Directory(joinPath(root, 'info'));
      if (!await info.exists()) continue;
      await for (final f in info.list()) {
        if (f is! File || !f.path.endsWith('.json')) continue;
        try {
          final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
          final id = baseName(f.path).replaceAll('.json', '');
          final item = TrashItem(
            id: id,
            trashRoot: root,
            originalPath: j['path'] as String,
            deletedAt: DateTime.parse(j['deletedAt'] as String),
            isDir: j['isDir'] as bool,
            size: (j['size'] as num).toInt(),
          );
          if (await FileSystemEntity.type(item.storedPath) != FileSystemEntityType.notFound) {
            items.add(item);
          }
        } on Object {
          // Info corrompido: ignora em vez de esconder o resto da lixeira.
        }
      }
    }
    items.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return items;
  }

  /// Restaura no local original (com sufixo " (1)" se o nome já estiver em uso). Retorna o caminho final.
  Future<String> restore(TrashItem item) async {
    final parent = parentOf(item.originalPath);
    await Directory(parent).create(recursive: true);
    final target = await uniquePath(parent, item.name);
    await renameAny(item.storedPath, target);
    await File(item.infoPath).delete();
    Tags.instance
      ..moved({item.originalPath: target})
      ..trashed(target, gone: false);
    await scanMedia([target]);
    return target;
  }

  /// Sai da lixeira na hora (rename para purge/, instantâneo) e o disco é limpo em segundo plano: pastas com
  /// centenas de milhares de arquivos (figurinhas do WhatsApp) levavam minutos no armazenamento do Android.
  Future<void> deleteForever(TrashItem item) async {
    final purge = Directory(joinPath(item.trashRoot, 'purge'));
    try {
      await purge.create(recursive: true);
      await renameAny(item.storedPath, joinPath(purge.path, item.id));
    } on FileSystemException {
      await deletePermanently(item.storedPath); // sem rename: apaga direto, como antes
    }
    final info = File(item.infoPath);
    if (await info.exists()) await info.delete();
    Tags.instance.purged(item.originalPath);
    purgeLater().ignore(); // em segundo plano; o que falhar fica para a próxima vez
  }

  static final _purging = <String, Future<void>>{}; // raiz -> limpeza em andamento
  // Pedidos que chegaram com a limpeza já rodando. Sem isso, um item renomeado para purge/ enquanto ela listava
  // a pasta pela última vez (vazia) ficava no disco até a lixeira abrir de novo.
  static final _again = <String>{};

  /// Apaga o que está em purge/, inclusive o que sobrou se o app fechou no meio. Um por raiz de cada vez.
  Future<void> purgeLater() async {
    final waits = <Future<void>>[];
    for (final root in _roots) {
      final running = _purging[root];
      if (running != null) _again.add(root); // a que está rodando dá mais uma volta antes de terminar
      waits.add(running ?? (_purging[root] = _purge(root)));
    }
    await Future.wait(waits);
  }

  Future<void> _purge(String root) async {
    await Future<void>.value(); // deixa purgeLater gravar no mapa antes do finally poder remover
    final dir = Directory(joinPath(root, 'purge'));
    try {
      // Item por item (a pasta fica): apagar a pasta inteira falha se outro item entrar no meio.
      while (true) {
        // Só uma pasta de verdade: se purge virou link, apagaríamos o conteúdo do destino.
        if (await FileSystemEntity.type(dir.path, followLinks: false) != FileSystemEntityType.directory) break;
        final left = await dir.list(followLinks: false).toList();
        if (left.isEmpty && !_again.remove(root)) break;
        for (final e in left) {
          await deletePermanently(e.path);
        }
      }
    } on FileSystemException {
      // Sem permissão ou em uso: fica para a próxima vez que a lixeira abrir.
    } finally {
      _again.remove(root);
      _purging.remove(root);
    }
  }
}
