import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'format.dart';
import 'fs.dart';
import 'moved_paths.dart';
import 'platform_bridge.dart';
import 'saf.dart';
import '../l10n/l10n.dart';

enum ConflictPolicy { keepBoth, overwrite, skip }

enum TransferState { queued, measuring, running, done, failed, cancelled }

/// Cópia/movimentação em andamento. A UI observa como ChangeNotifier.
class TransferTask extends ChangeNotifier {
  TransferTask({
    required this.sources,
    required this.targetDir,
    required this.move,
    this.policy = ConflictPolicy.keepBoth,
  }) : _back = null;

  /// Desfaz [done]: cada item volta para a pasta e o nome que tinha.
  TransferTask.undo(TransferTask done)
    : sources = [...done.moved.values],
      targetDir = parentOf(done.moved.keys.first),
      move = true,
      policy = ConflictPolicy.keepBoth,
      _back = {for (final e in done.moved.entries) e.value: e.key};

  final Map<String, String>? _back; // ao desfazer: onde está -> onde estava

  /// Itens de [sources] que saíram do lugar: onde estavam -> onde ficaram.
  final Map<String, String> moved = {};
  bool _replacedAny = false;

  /// Dá para voltar atrás? Só um "mover" que terminou bem e não substituiu nada: o que foi substituído não volta.
  bool get undoable =>
      move && _back == null && state == TransferState.done && errors.isEmpty && !_replacedAny && moved.isNotEmpty;

  List<String> sources;
  String targetDir;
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
  final _landed =
      <String, String>{}; // origem -> destino, quando não foi o pedido ("substituir" que virou "manter os dois")
  final _placed = <String>{}; // destinos gravados nesta tarefa, em minúsculas (o Android e o Windows não diferenciam)
  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);

  /// É o "Desfazer" de outra tarefa.
  bool get undoing => _back != null;

  String get title => undoing
      ? currentL10n.coreUndoing
      : move
      ? currentL10n.coreMoving
      : currentL10n.coreCopying;
  double get progress => totalBytes > 0 ? (doneBytes / totalBytes).clamp(0, 1) : 0;
  bool get finished => state.index >= TransferState.done.index;

  @protected
  bool get cancelRequested => _cancel;

  @mustCallSuper
  void cancel() {
    _cancel = true;
    _pauseClock(false);
    _gate?.complete(); // pausada: acorda para parar
    _gate = null;
    if (state != TransferState.queued) return;
    state = TransferState.cancelled; // nem começou
    tick(force: true);
  }

  // ---- Pausa e fila ----

  Completer<void>? _gate; // existe enquanto está pausada
  int _waiting = 0;
  TransferTask? _owner;

  /// Dá para pausar? Só o que copia bloco a bloco por aqui.
  bool get canPause => true;

  /// Entra na fila: divide o armazenamento com as outras cópias, então espera a vez.
  bool get queues => true;

  bool get paused => _gate != null;

  /// A pausa foi pedida, mas o bloco (ou o arquivo, em Android/data) atual ainda está terminando.
  bool get pausing => paused && _waiting == 0;

  void pause() {
    if (finished || paused || !canPause || state == TransferState.queued) return;
    _gate = Completer<void>();
    _pauseClock(true);
    tick(force: true);
  }

  void resume() {
    final gate = _gate;
    if (gate == null) return;
    _gate = null;
    _pauseClock(false);
    gate.complete();
    tick(force: true);
  }

  // O tempo parado não conta na velocidade.
  void _pauseClock(bool stop) {
    if (state == TransferState.running) stop ? _clock.stop() : _clock.start();
  }

  /// Pausas e cancelamento desta tarefa seguem os de [task], da qual ela é uma parte.
  void partOf(TransferTask task) => _owner = task;

  /// Chamado entre blocos e entre arquivos: segura a cópia enquanto estiver pausada.
  @protected
  Future<void> checkpoint() async {
    if (_owner case final o?) return o.checkpoint();
    while (_gate != null) {
      _waiting++;
      if (_waiting == 1) tick(force: true);
      await _gate!.future;
      _waiting--;
    }
  }

  /// Põe na fila, antes de [run].
  void enqueue() => state = TransferState.queued;

  /// Saiu da fila: [run] vem em seguida.
  void dequeue() {
    if (state == TransferState.queued) state = TransferState.measuring;
  }

  /// Na fila, os itens (ou a pasta de destino) mudaram de lugar por causa de outra tarefa: segue atrás.
  void relocate(Map<String, String> moves) {
    if (state != TransferState.queued || _back != null) return;
    sources = movedPaths(sources, moves);
    targetDir = movedPath(targetDir, moves);
  }

  /// Testes: faz o "mover" ignorar o rename, como entre volumes diferentes (interno -> cartão SD).
  @visibleForTesting
  static bool debugForceCopyMove = false;

  /// Caminhos locais que mudaram, para atualizar o índice: destinos (inclusive os sobrescritos, que não
  /// mudam o mtime da pasta) e, ao mover, as origens.
  List<String> get touched => [
    for (final s in sources) _back?[s] ?? joinPath(targetDir, baseName(s)),
    if (move) ...sources,
  ];

  String _dirFor(String source) => switch (_back?[source]) {
    final was? => parentOf(was),
    null => targetDir,
  };

  /// Média em bytes/s; null no primeiro segundo (ainda não diz nada).
  int? get speed =>
      _clock.elapsedMilliseconds < 1000 ? null : (doneBytes - skippedBytes) * 1000 ~/ _clock.elapsedMilliseconds;

  /// "12 MB de 40 MB · 5 MB/s · 6 s".
  String get progressText {
    final v = finished || paused ? null : speed;
    return [
      currentL10n.coreBytesOf(formatBytes(doneBytes), formatBytes(totalBytes)),
      if (v != null && v > 0) ...[
        '${formatBytes(v)}/s',
        if (totalBytes > doneBytes) formatRemaining(Duration(seconds: (totalBytes - doneBytes) ~/ v)),
      ],
    ].join(' · ');
  }

  @protected
  void startRunning() {
    state = TransferState.running;
    _clock.reset();
    if (!paused) _clock.start();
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
        // Também pelo caminho real: "/sdcard/DCIM" e "/storage/emulated/0/DCIM" são a mesma pasta, e copiar
        // uma para dentro da outra só pararia com o disco cheio. A origem em si não é resolvida: mover um
        // link para dentro da pasta que ele aponta é legítimo.
        final into = _dirFor(s);
        if (isWithin(s, into) || isWithin(joinPath(_real(parentOf(s)), baseName(s)), _real(into))) {
          throw FileSystemException(currentL10n.coreCopyIntoItself, s);
        }
      }
      for (final s in sources) {
        totalBytes += _sizes[s] = (await measure(s)).$1;
      }
      startRunning();
      final touched = <String>[];
      for (final s in sources) {
        await checkpoint();
        if (_cancel) break;
        final target = await _destinationFor(s);
        if (target == null) continue;
        final (dest, replace) = target;
        _placed.add(dest.toLowerCase());
        touched
          ..add(s)
          ..add(dest);
        _replacedAny = _replacedAny || replace;
        final ok = replace ? await _replace(s, dest) : await _transfer(s, dest);
        if (move && ok) moved[s] = _landed.remove(s) ?? dest;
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

  static String _real(String path) {
    try {
      return Directory(path).resolveSymbolicLinksSync();
    } on FileSystemException {
      return path; // ainda não existe: fica o caminho como veio
    }
  }

  /// "Substituir". Pasta sobre pasta junta o conteúdo, como no Windows: o que só existe no destino fica.
  /// Arquivo: grava ao lado e troca num rename só (atômico); se falhar, o destino antigo continua intacto. No
  /// "mover", a origem só sai depois que a troca deu certo.
  Future<bool> _replace(String source, String dest) async {
    if (await safDoc(parentOf(dest)) != null) return _safReplace(source, dest);
    // Sem seguir links: juntar "dentro" de um link gravaria (ou moveria) arquivos de outro lugar.
    bool isRealDir(String p) => FileSystemEntity.typeSync(p, followLinks: false) == FileSystemEntityType.directory;
    if (isRealDir(source) && isRealDir(dest)) {
      var ok = true;
      for (final e in await Directory(source).list(followLinks: false).toList()) {
        await checkpoint();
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
      return _transfer(source, _landed[source] = await uniquePath(parentOf(dest), baseName(dest)));
    }
    // Mesmo volume: um rename troca o destino de uma vez (rename do POSIX e MoveFileEx com REPLACE_EXISTING
    // no Windows substituem atomicamente). Nunca há um momento sem nenhuma das duas versões.
    if (move && await _renameInto(source, dest)) return true;
    final staging = await uniquePath(parentOf(dest), '.${baseName(dest)}.nexa-tmp');
    final copied = move ? <String>[] : null;
    if (!await _copy(source, staging, copied) || _cancel) {
      await deletePermanently(staging).catchError((_) {});
      return false;
    }
    try {
      // Sem apagar o destino antes: se a troca falhar (arquivo em uso, sem permissão), ele fica como estava.
      await File(staging).rename(dest);
    } on FileSystemException {
      await deletePermanently(staging).catchError((_) {});
      rethrow;
    }
    if (move) await _removeMoved(source, copied!);
    return true;
  }

  /// (destino, substituir?) ou null para pular.
  Future<(String, bool)?> _destinationFor(String source) async {
    final name = baseName(_back?[source] ?? source), targetDir = _dirFor(source);
    final dest = joinPath(targetDir, name);
    if (await entryType(dest) == FileSystemEntityType.notFound) return (dest, false);
    if ((isWithin(dest, source) && isWithin(source, dest)) || await _sameItem(source, dest)) {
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

  /// O mesmo item por outro caminho (link, "/sdcard" x "/storage/emulated/0"). Substituir um pelo outro o
  /// apagaria; o "manter os dois" vira cópia com outro nome e o mover não faz nada.
  static Future<bool> _sameItem(String a, String b) async {
    try {
      return await FileSystemEntity.identical(a, b);
    } on FileSystemException {
      return false;
    }
  }

  /// Mover no mesmo volume: só renomeia (instantâneo, não gasta espaço). false = não deu (outro volume).
  Future<bool> _renameInto(String source, String dest) async {
    if (debugForceCopyMove) return false;
    try {
      await renameAny(source, dest);
    } on FileSystemException {
      return false; // volumes diferentes (ex.: interno -> cartão SD): copiar e apagar
    }
    doneBytes += _sizes[source] ?? (await measure(dest)).$1;
    doneFiles++;
    tick();
    return true;
  }

  /// Retorna true se concluiu (no "mover", a origem só é apagada nesse caso).
  Future<bool> _transfer(String source, String dest) async {
    if (move && await _renameInto(source, dest)) return true;
    final copied = move ? <String>[] : null;
    final ok = await _copy(source, dest, copied) && !_cancel;
    if (move && ok) await _removeMoved(source, copied!);
    return ok;
  }

  /// Fim do "mover" entre volumes: apaga da origem só os arquivos que foram copiados, e as pastas que
  /// ficaram vazias. Um arquivo que chegou na pasta durante a cópia (download, câmera) não some junto.
  Future<void> _removeMoved(String source, List<String> copied) async {
    if (await safDoc(source) != null) return deletePermanently(source); // veio inteira de Android/data|obb
    for (final f in copied) {
      await File(f).delete(); // falha (cartão só leitura) aparece como erro da tarefa, como antes
    }
    if (await FileSystemEntity.type(source, followLinks: false) != FileSystemEntityType.directory) return;
    final dirs = [
      ...(await Directory(
        source,
      ).list(recursive: true, followLinks: false).toList()).whereType<Directory>().map((d) => d.path),
      source,
    ]..sort((a, b) => b.length.compareTo(a.length)); // mais fundas primeiro
    for (final d in dirs) {
      await Directory(d).delete().catchError((_) => Directory(d)); // sem recursive: só se estiver vazia
    }
  }

  /// "Substituir" dentro de Android/data|obb. Arquivo sobre arquivo troca pelo SAF (grava ao lado antes de apagar
  /// o antigo). Com pasta de um dos lados ficam os dois: juntar pastas pelo SAF não foi feito.
  Future<bool> _safReplace(String source, String dest) async {
    if (await entryType(source) != FileSystemEntityType.file || await entryType(dest) != FileSystemEntityType.file) {
      return _transfer(source, _landed[source] = await uniquePath(parentOf(dest), baseName(dest)));
    }
    current = baseName(source);
    final from = await safDoc(source);
    final temp = from == null ? null : await uniquePath((await appTempDir()).path, baseName(source));
    try {
      if (from != null) await safCopyOut(from, source, temp!);
      final n = await safReplaceFile(temp ?? source, dest);
      if (from == null) doneBytes += n;
    } finally {
      if (temp != null) await deletePermanently(temp);
    }
    doneFiles++;
    tick();
    if (move) await _removeMoved(source, [source]);
    return true;
  }

  /// Arquivos comuns em [path] (ele mesmo, se for arquivo), sem links.
  static Future<List<String>> _filesIn(String path) async =>
      switch (await FileSystemEntity.type(path, followLinks: false)) {
        FileSystemEntityType.file => [path],
        FileSystemEntityType.directory => (await Directory(
          path,
        ).list(recursive: true, followLinks: false).toList()).whereType<File>().map((f) => f.path).toList(),
        _ => const [],
      };

  /// Android/data|obb (SAF) de um dos lados: ali o Android não deixa usar File. true = copiado por aqui.
  /// [copied]: no "mover" de uma pasta comum para o SAF, recebe os arquivos que existiam antes da cópia (os que
  /// chegarem durante a cópia não foram copiados e não podem ser apagados).
  Future<bool> _safCopy(String source, String dest, List<String>? copied) async {
    final from = await safDoc(source), into = await safDoc(parentOf(dest));
    if (from == null && into == null) return false;
    // Link comum: o caminho normal recusa e avisa (o SAF o pularia sem dizer nada).
    if (from == null && await FileSystemEntity.type(source, followLinks: false) == FileSystemEntityType.link) {
      return false;
    }
    current = baseName(source);
    if (into == null) {
      await safCopyOut(from!, source, dest); // o tamanho da origem SAF não entrou no total
      tick();
      return true;
    }
    var src = source;
    String? temp;
    if (from != null) {
      // De uma pasta liberada para outra: passa por uma cópia temporária.
      temp = await uniquePath((await appTempDir()).path, baseName(source));
      await safCopyOut(from, source, temp);
      src = temp;
    }
    final before = from == null && copied != null ? await _filesIn(source) : const <String>[];
    try {
      final n = await safCopyIn(into, src, baseName(dest));
      if (from == null) doneBytes += n;
      copied?.addAll(before);
    } finally {
      if (temp != null) await deletePermanently(temp);
    }
    tick();
    return true;
  }

  /// Retorna false se algo falhou (nesse caso a origem não é apagada num "mover").
  /// [copied]: recebe as origens copiadas por inteiro (para o "mover" apagar só essas).
  Future<bool> _copy(String source, String dest, [List<String>? copied]) async {
    if (await _safCopy(source, dest, copied)) return true;
    final type = await FileSystemEntity.type(source, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await Directory(dest).create(recursive: true);
      var ok = true;
      await for (final e in Directory(source).list(followLinks: false)) {
        await checkpoint();
        if (_cancel) break;
        ok = await _copy(e.path, joinPath(dest, baseName(e.path)), copied) && ok;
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
    var created = false; // só apaga o destino em caso de erro se foi esta cópia que o criou
    try {
      input = await File(source).open();
      // Exclusivo: o destino é sempre um nome livre. Se outro processo (ou outra colagem ao mesmo tempo)
      // o ocupou depois da checagem, falha em vez de truncar e misturar dois arquivos num só.
      await File(dest).create(exclusive: true);
      created = true;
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
        if (paused || _owner != null) await checkpoint();
      }
      await out.flush();
      await out.close();
      out = null;
      copyPermissions(source, dest);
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
      copied?.add(source);
      return true;
    } on Object catch (e) {
      await out?.close().catchError((_) {});
      // Não deixa uma cópia pela metade que pareça um arquivo válido.
      if (created) await File(dest).delete().catchError((_) => File(dest));
      errors.add(e is FileSystemException ? '${e.message}: ${e.path ?? source}' : '$e');
      return false;
    } finally {
      await input?.close().catchError((_) {});
    }
  }
}
