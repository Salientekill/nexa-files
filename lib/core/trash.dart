import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'fs.dart';
import 'jobs.dart';
import 'merge_dir.dart';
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
    this.sized = true,
  });

  final String id;
  final String trashRoot;
  final String originalPath;
  final DateTime deletedAt;
  final bool isDir;
  final int size;

  /// Pasta que acabou de chegar ainda está sendo somada: até lá, [size] é 0.
  final bool sized;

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
    // A pasta é somada depois, já na lixeira: com milhares de figurinhas a soma levava minutos, e mover é um instante.
    final isDir = type == FileSystemEntityType.directory;
    final size = isDir ? 0 : (await measure(path)).$1;
    final item = TrashItem(
      id: '${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(1 << 32).toRadixString(36)}',
      trashRoot: root,
      originalPath: path,
      deletedAt: DateTime.now(),
      isDir: isDir,
      size: size,
      sized: !isDir,
    );
    // Grava o info antes de mover: se o rename falhar, só sobra um .json órfão (inofensivo).
    await File(item.infoPath).writeAsString(
      _info(item, isDir ? null : size),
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
    if (isDir) _sizeLater(item);
    return item;
  }

  static String _info(TrashItem item, int? size) => jsonEncode({
    'path': item.originalPath,
    'deletedAt': item.deletedAt.toIso8601String(),
    'isDir': item.isDir,
    'size': size,
  });

  /// Muda quando o tamanho de uma pasta fica pronto.
  static final changes = ValueNotifier(0);
  static final _sizing = <String, Future<void>>{};

  @visibleForTesting
  static Future<void> get settled => Future.wait([..._sizing.values]);

  void _sizeLater(TrashItem item) => _sizing[item.id] ??= () async {
    try {
      final (size, _) = await measure(item.storedPath);
      final info = File(item.infoPath);
      if (!await info.exists()) return; // já voltou, ou saiu de vez
      final next = File('${item.infoPath}.novo');
      await next.writeAsString(_info(item, size), flush: true);
      if (await info.exists()) {
        await next.rename(info.path);
        changes.value++;
      } else {
        await next.delete();
      }
    } on FileSystemException {
      // Fica para a próxima vez que a lixeira abrir.
    } finally {
      _sizing.remove(item.id)?.ignore();
    }
  }();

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
            size: (j['size'] as num?)?.toInt() ?? 0,
            sized: j['size'] != null,
          );
          if (await FileSystemEntity.type(item.storedPath) != FileSystemEntityType.notFound) {
            items.add(item);
            if (!item.sized) _sizeLater(item); // o app fechou antes de somar
          }
        } on Object {
          // Info corrompido: ignora em vez de esconder o resto da lixeira.
        }
      }
    }
    items.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return items;
  }

  /// A pasta de [item] já existe de novo (o WhatsApp recria as dele): o conteúdo vai voltar para dentro dela.
  Future<bool> merges(TrashItem item) async =>
      item.isDir &&
      await FileSystemEntity.type(item.originalPath, followLinks: false) == FileSystemEntityType.directory;

  /// Restaura no local original e devolve o caminho final. Uma pasta que já existe recebe o conteúdo de volta (ver
  /// [mergeDir]); um arquivo com o nome já em uso volta com sufixo " (1)". [onJob] recebe a mesclagem, para poder
  /// parar, e [onProgress], quantos itens já voltaram.
  Future<String> restore(
    TrashItem item, {
    void Function(int done)? onProgress,
    void Function(Job<int> job)? onJob,
  }) async {
    final parent = parentOf(item.originalPath);
    await Directory(parent).create(recursive: true);
    final String target;
    if (await merges(item)) {
      target = item.originalPath;
      final from = item.storedPath;
      final job = Job.start((report) => mergeDir(from, target, report), onProgress: onProgress);
      onJob?.call(job);
      final failed = await job.result;
      if (failed > 0) throw FileSystemException(currentL10n.trashPartly(failed), target); // o resto segue na lixeira
      await Directory(from).delete();
    } else {
      target = await uniquePath(parent, item.name);
      await renameAny(item.storedPath, target);
    }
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
    var started = false;
    for (final root in _roots) {
      final running = _purging[root];
      started |= running == null;
      if (running != null) _again.add(root); // a que está rodando dá mais uma volta antes de terminar
      waits.add(running ?? (_purging[root] = _purge(root)));
    }
    final all = Future.wait(waits);
    if (started) onPurge?.call(all);
    await all;
  }

  /// Recebe cada limpeza que começa, para mostrar o andamento se ela demorar.
  static void Function(Future<void> work)? onPurge;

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
