import 'dart:io';

import 'package:flutter/foundation.dart';

import 'fs.dart';
import 'platform_bridge.dart';
import '../l10n/l10n.dart';

enum ConflictPolicy { keepBoth, overwrite, skip }

enum TransferState { measuring, running, done, failed, cancelled }

/// Cópia/movimentação em andamento. A UI observa como ChangeNotifier.
class TransferTask extends ChangeNotifier {
  TransferTask({
    required this.sources,
    required this.targetDir,
    required this.move,
    this.policy = ConflictPolicy.keepBoth,
  });

  final List<String> sources;
  final String targetDir;
  final bool move;
  final ConflictPolicy policy;

  TransferState state = TransferState.measuring;
  int totalBytes = 0;
  int doneBytes = 0;
  int doneFiles = 0;
  String current = '';
  final List<String> errors = [];
  bool _cancel = false;
  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);

  String get title => move ? currentL10n.coreMoving : currentL10n.coreCopying;
  double get progress => totalBytes > 0 ? (doneBytes / totalBytes).clamp(0, 1) : 0;
  bool get finished => state.index >= TransferState.done.index;

  void cancel() => _cancel = true;

  void _tick({bool force = false}) {
    final now = DateTime.now();
    if (force || now.difference(_lastNotify).inMilliseconds > 120) {
      _lastNotify = now;
      notifyListeners();
    }
  }

  Future<void> run() async {
    try {
      for (final s in sources) {
        if (isWithin(s, targetDir)) {
          throw FileSystemException(currentL10n.coreCopyIntoItself, s);
        }
      }
      for (final s in sources) {
        totalBytes += (await measure(s)).$1;
      }
      state = TransferState.running;
      _tick(force: true);
      final touched = <String>[];
      for (final s in sources) {
        if (_cancel) break;
        final target = await _destinationFor(s);
        if (target == null) continue;
        final (dest, replace) = target;
        touched
          ..add(s)
          ..add(dest);
        if (!replace) {
          await _transfer(s, dest);
          continue;
        }
        // Substituir: grava ao lado e só troca quando deu certo. Se falhar, o destino antigo continua intacto.
        final staging = await uniquePath(targetDir, '.${baseName(dest)}.nexa-tmp');
        if (await _transfer(s, staging)) {
          await deletePermanently(dest);
          FileSystemEntity.isDirectorySync(staging)
              ? await Directory(staging).rename(dest)
              : await File(staging).rename(dest);
        } else {
          await deletePermanently(staging);
        }
      }
      state = _cancel ? TransferState.cancelled : TransferState.done;
      await scanMedia(touched);
    } catch (e) {
      errors.add(e is FileSystemException ? '${e.message}: ${e.path ?? ''}' : '$e');
      state = TransferState.failed;
    }
    _tick(force: true);
  }

  /// (destino, substituir?) ou null para pular.
  Future<(String, bool)?> _destinationFor(String source) async {
    final name = baseName(source);
    final dest = joinPath(targetDir, name);
    final exists = await FileSystemEntity.type(dest, followLinks: false) != FileSystemEntityType.notFound;
    if (!exists) return (dest, false);
    if (isWithin(dest, source) && isWithin(source, dest)) {
      // Mesmo lugar: copiar vira "nome (1)", mover não faz nada.
      return move ? null : (await uniquePath(targetDir, name), false);
    }
    switch (policy) {
      case ConflictPolicy.skip:
        doneBytes += (await measure(source)).$1;
        return null;
      case ConflictPolicy.keepBoth:
        return (await uniquePath(targetDir, name), false);
      case ConflictPolicy.overwrite:
        // Apagar um destino que contém a origem apagaria a própria origem.
        if (isWithin(dest, source)) return (await uniquePath(targetDir, name), false);
        return (dest, true);
    }
  }

  /// Retorna true se concluiu (no "mover", a origem só é apagada nesse caso).
  Future<bool> _transfer(String source, String dest) async {
    if (move) {
      try {
        // Mesmo volume: renomear é instantâneo e não gasta espaço.
        final type = await FileSystemEntity.type(source, followLinks: false);
        type == FileSystemEntityType.directory ? await Directory(source).rename(dest) : await File(source).rename(dest);
        doneBytes += (await measure(dest)).$1;
        doneFiles++;
        _tick();
        return true;
      } on FileSystemException {
        // Volumes diferentes (ex.: interno -> cartão SD): cai para copiar e apagar.
      }
    }
    final ok = await _copy(source, dest) && !_cancel;
    if (move && ok) await deletePermanently(source);
    return ok;
  }

  /// Retorna false se algo falhou (nesse caso a origem não é apagada num "mover").
  Future<bool> _copy(String source, String dest) async {
    final type = await FileSystemEntity.type(source, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await Directory(dest).create(recursive: true);
      var ok = true;
      await for (final e in Directory(source).list(followLinks: false)) {
        if (_cancel) break;
        ok = await _copy(e.path, joinPath(dest, baseName(e.path))) && ok;
      }
      if (!_cancel) return ok;
      // Cancelou: não deixa pasta vazia criada por esta cópia ("BigTest (1)"). delete() sem recursive
      // falha se já houver arquivos copiados, e esses ficam.
      await Directory(dest).delete().catchError((_) => Directory(dest));
      return false;
    }
    if (type != FileSystemEntityType.file) return true;
    current = baseName(source);
    final out = File(dest).openWrite();
    try {
      await for (final chunk in File(source).openRead()) {
        if (_cancel) break;
        out.add(chunk);
        doneBytes += chunk.length;
        _tick();
      }
      await out.flush();
      await out.close();
      if (_cancel) {
        await File(dest).delete(); // não deixa arquivo pela metade
        return false;
      }
      final modified = await File(source).lastModified();
      await File(dest).setLastModified(modified);
      doneFiles++;
      return true;
    } on Object catch (e) {
      await out.close().catchError((_) {});
      // Não deixa uma cópia pela metade que pareça um arquivo válido.
      await File(dest).delete().catchError((_) => File(dest));
      errors.add(e is FileSystemException ? '${e.message}: ${e.path ?? source}' : '$e');
      return false;
    }
  }
}
