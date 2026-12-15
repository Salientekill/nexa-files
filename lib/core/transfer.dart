import 'dart:io';

import 'package:flutter/foundation.dart';

import 'format.dart';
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
  @protected
  int skippedBytes = 0; // já estavam prontos (retomada, pulados): contam no progresso, não na velocidade
  int doneFiles = 0;
  String current = '';
  final List<String> errors = [];
  bool _cancel = false;
  final _clock = Stopwatch(); // desde que os bytes começaram a andar
  final _sizes = <String, int>{}; // origem -> bytes, medidos uma vez só
  final _placed = <String>{}; // destinos gravados nesta tarefa, em minúsculas (o Android e o Windows não diferenciam)
  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);

  String get title => move ? currentL10n.coreMoving : currentL10n.coreCopying;
  double get progress => totalBytes > 0 ? (doneBytes / totalBytes).clamp(0, 1) : 0;
  bool get finished => state.index >= TransferState.done.index;

  @protected
  bool get cancelRequested => _cancel;

  @mustCallSuper
  void cancel() => _cancel = true;

  /// Caminhos locais que mudaram, para atualizar o índice: destinos (inclusive os sobrescritos, que não
  /// mudam o mtime da pasta) e, ao mover, as origens.
  List<String> get touched => [for (final s in sources) joinPath(targetDir, baseName(s)), if (move) ...sources];

  /// Média em bytes/s; null no primeiro segundo (ainda não diz nada).
  int? get speed =>
      _clock.elapsedMilliseconds < 1000 ? null : (doneBytes - skippedBytes) * 1000 ~/ _clock.elapsedMilliseconds;

  /// "12 MB de 40 MB • 5 MB/s • 6 s".
  String get progressText {
    final v = finished ? null : speed;
    return [
      currentL10n.coreBytesOf(formatBytes(doneBytes), formatBytes(totalBytes)),
      if (v != null && v > 0) ...[
        '${formatBytes(v)}/s',
        if (totalBytes > doneBytes) formatRemaining(Duration(seconds: (totalBytes - doneBytes) ~/ v)),
      ],
    ].join(' • ');
  }

  @protected
  void startRunning() {
    state = TransferState.running;
    _clock
      ..reset()
      ..start();
    tick(force: true);
  }

  @protected
  void tick({bool force = false}) {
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
        totalBytes += _sizes[s] = (await measure(s)).$1;
      }
      startRunning();
      final touched = <String>[];
      for (final s in sources) {
        if (_cancel) break;
        final target = await _destinationFor(s);
        if (target == null) continue;
        final (dest, replace) = target;
        _placed.add(dest.toLowerCase());
        touched
          ..add(s)
          ..add(dest);
        replace ? await _replace(s, dest) : await _transfer(s, dest);
      }
      state = _cancel ? TransferState.cancelled : TransferState.done;
      await scanMedia(touched);
    } catch (e) {
      errors.add(e is FileSystemException ? '${e.message}: ${e.path ?? ''}' : '$e');
      state = TransferState.failed;
    }
    _clock.stop();
    tick(force: true);
  }

  /// "Substituir". Pasta sobre pasta junta o conteúdo, como no Windows: o que só existe no destino fica.
  /// Arquivo: grava ao lado e só troca quando deu certo; se falhar, o destino antigo continua intacto.
  Future<bool> _replace(String source, String dest) async {
    // Sem seguir links: juntar "dentro" de um link gravaria (ou moveria) arquivos de outro lugar.
    bool isRealDir(String p) => FileSystemEntity.typeSync(p, followLinks: false) == FileSystemEntityType.directory;
    if (isRealDir(source) && isRealDir(dest)) {
      var ok = true;
      for (final e in await Directory(source).list(followLinks: false).toList()) {
        if (_cancel) return false;
        final to = joinPath(dest, baseName(e.path));
        final exists = await FileSystemEntity.type(to, followLinks: false) != FileSystemEntityType.notFound;
        ok = (exists ? await _replace(e.path, to) : await _transfer(e.path, to)) && ok;
      }
      // Sem recursive: só sai se tudo foi mesmo movido.
      if (move && ok) await Directory(source).delete().catchError((_) => Directory(source));
      return ok;
    }
    // Arquivo com o nome de uma pasta (ou o contrário): substituir apagaria tudo o que há nela. Ficam os dois.
    if (isRealDir(source) != isRealDir(dest)) {
      return _transfer(source, await uniquePath(parentOf(dest), baseName(dest)));
    }
    final staging = await uniquePath(parentOf(dest), '.${baseName(dest)}.nexa-tmp');
    if (!await _transfer(source, staging)) {
      await deletePermanently(staging);
      return false;
    }
    try {
      await deletePermanently(dest);
      await File(staging).rename(dest);
    } on FileSystemException {
      // Destino em uso ou sem permissão: devolve o que foi movido, em vez de deixá-lo num nome escondido.
      if (move && !await File(source).exists()) {
        await File(staging).rename(source);
      } else if (await File(source).exists()) {
        await deletePermanently(staging);
      }
      rethrow;
    }
    return true;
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
        doneBytes += _sizes[source] ?? 0;
        return null;
      case ConflictPolicy.keepBoth:
        return (await uniquePath(targetDir, name), false);
      case ConflictPolicy.overwrite:
        // Apagar um destino que contém a origem apagaria a própria origem. E "substituir" vale para o que já estava
        // lá: dois itens selecionados com o mesmo nome ficam os dois.
        if (isWithin(dest, source) || _placed.contains(dest.toLowerCase())) {
          return (await uniquePath(targetDir, name), false);
        }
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
        doneBytes += _sizes[source] ?? (await measure(dest)).$1;
        doneFiles++;
        tick();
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
    if (type != FileSystemEntityType.file) {
      // Link: não copiado. false para o "mover" não apagar a origem achando que foi tudo.
      errors.add(currentL10n.coreLinkNotCopied(source));
      return false;
    }
    current = baseName(source);
    RandomAccessFile? input, out;
    try {
      input = await File(source).open();
      out = await File(dest).open(mode: FileMode.write);
      // Lê e grava um bloco por vez: ler mais rápido do que grava (interno -> cartão SD) juntava
      // gigabytes na RAM.
      final buffer = Uint8List(1 << 20);
      while (!_cancel) {
        final n = await input.readInto(buffer);
        if (n == 0) break;
        await out.writeFrom(buffer, 0, n);
        doneBytes += n;
        tick();
      }
      await out.flush();
      await out.close();
      out = null;
      if (_cancel) {
        await File(dest).delete(); // não deixa arquivo pela metade
        return false;
      }
      try {
        await File(dest).setLastModified(await File(source).lastModified());
      } on FileSystemException {
        // Alguns cartões/pendrives não deixam mudar a data: a cópia está completa mesmo assim.
      }
      doneFiles++;
      return true;
    } on Object catch (e) {
      await out?.close().catchError((_) {});
      // Não deixa uma cópia pela metade que pareça um arquivo válido.
      await File(dest).delete().catchError((_) => File(dest));
      errors.add(e is FileSystemException ? '${e.message}: ${e.path ?? source}' : '$e');
      return false;
    } finally {
      await input?.close().catchError((_) {});
    }
  }
}
