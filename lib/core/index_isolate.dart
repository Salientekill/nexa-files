import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import 'analysis.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'jobs.dart';
import 'storage_index.dart';

// Isolate do índice: criado uma vez e mantido vivo. É o único dono dos [StorageIndex] em memória:
// carrega, varre, atualiza e salva ali dentro, e responde consultas pequenas (uma página, totais,
// prévias). A thread da interface nunca copia nem percorre o índice.

/// Totais de uma pasta do índice (já incluem as subpastas).
class NodeSummary {
  const NodeSummary({this.size = 0, this.files = 0, this.dirs = 0, this.newest = 0, this.kinds = const {}});

  NodeSummary.of(IndexDir d)
    : size = d.size,
      files = d.fileCount,
      dirs = d.dirCount,
      newest = d.newest,
      kinds = {
        for (final k in FileKind.values)
          if (d.kindSizes[k.index] > 0) k: d.kindSizes[k.index],
      };

  final int size, files, dirs, newest;
  final Map<FileKind, int> kinds;
}

/// O que a interface sabe de um índice: a raiz, quando foi feito e os totais dela. Cada geração
/// (varredura/atualização que achou mudanças) chega como um objeto novo: a identidade dele é a geração.
class IndexInfo {
  IndexInfo.of(StorageIndex idx, {this.folders = const {}})
    : root = idx.root,
      scannedAt = idx.scannedAt,
      summary = NodeSummary.of(idx.tree);

  final String root;
  DateTime scannedAt; // avança sozinha quando uma atualização confere que nada mudou
  final NodeSummary summary;

  /// As maiores pastas (até 2 níveis abaixo da raiz) -> bytes, para o histórico.
  final Map<String, int> folders;

  bool covers(String path) => isWithin(root, path);
}

/// Uma página de uma lista do índice: o total e os bytes da lista inteira, e os itens pedidos.
typedef ItemsChunk = ({int total, int bytes, List<AnalysisItem> items});

/// Passado a cada consulta: progresso para a interface e um gancho de cancelamento.
class QueryContext {
  QueryContext._(this.report, this.stage);
  final Report report;
  final OnStage stage;
  void Function()? _onCancel;
  bool cancelled = false;

  /// Chamado se a interface cancelar a consulta (ex.: encerrar um isolate de hash).
  void onCancel(void Function() f) => _onCancel = f;

  void _cancel() {
    cancelled = true;
    _onCancel?.call();
  }
}

typedef IndexQuery<T> = FutureOr<T> Function(StorageIndex idx, QueryContext ctx);

// ---------------------------------------------------------------------------------------------
// Cache dentro do isolate do índice: as últimas listas consultadas (para paginar sem refazer).

const _cacheSlots = 4;
final _cache = <(StorageIndex, String, Object)>[];

/// Resultado de [build] para (geração, [key]), refeito só quando o índice muda. Roda no isolate do índice.
T cachedIn<T extends Object>(StorageIndex idx, String key, T Function() build) {
  final i = _cache.indexWhere((c) => identical(c.$1, idx) && c.$2 == key);
  final hit = i < 0 ? (idx, key, build()) : _cache.removeAt(i);
  _cache.insert(0, hit);
  if (_cache.length > _cacheSlots) _cache.removeLast();
  return hit.$3 as T;
}

final _pinned = <String, (StorageIndex, Object)>{};

/// Guarda [value] para (geração, [key]) até o índice mudar (ex.: listas das recomendações).
void pin(StorageIndex idx, String key, Object value) => _pinned[key] = (idx, value);

T? pinnedIn<T>(StorageIndex idx, String key) {
  final p = _pinned[key];
  return p != null && identical(p.$1, idx) ? p.$2 as T : null;
}

/// Solta o que pertence a gerações que não estão mais em uso (não segura um índice velho inteiro).
void _purge(Iterable<StorageIndex> live) {
  bool dead(StorageIndex i) => !live.any((l) => identical(l, i));
  _cache.removeWhere((c) => dead(c.$1));
  _pinned.removeWhere((_, p) => dead(p.$1));
}

/// Página [offset]..[offset]+[limit] da lista [key] (FileHits ou lista de itens).
ItemsChunk pageOf(
  StorageIndex idx,
  String key,
  Iterable<AnalysisItem> Function(StorageIndex) build,
  int offset,
  int limit, {
  ItemSort? sort,
}) {
  final all = sort == null
      ? cachedIn(idx, key, () => build(idx))
      : cachedIn<Iterable<AnalysisItem>>(
          idx,
          '$key:${sort.name}',
          () => switch (build(idx)) {
            final FileHits h => h.sorted(sort),
            final list => sortItems(list, sort),
          },
        );
  return switch (all) {
    final FileHits h => (total: h.length, bytes: h.totalBytes, items: h.page(offset, limit)),
    _ => (total: all.length, bytes: all.fold(0, (s, i) => s + i.size), items: all.skip(offset).take(limit).toList()),
  };
}

// ---------------------------------------------------------------------------------------------
// Protocolo. Interface -> isolate: (id, operação). Isolate -> interface: (id, arquivos, pasta) de
// progresso, (id, true, valor) ou (id, false, erro, pilha).

sealed class _Op {
  const _Op();
}

class _Load extends _Op {
  const _Load(this.root, this.dir);
  final String root, dir;
}

class _Scan extends _Op {
  const _Scan(this.root, this.dir);
  final String root;
  final String? dir;
}

class _Refresh extends _Op {
  const _Refresh(this.root, this.dirty, this.dir);
  final String root;
  final List<String> dirty;
  final String? dir;
}

class _Query extends _Op {
  const _Query(this.root, this.query);
  final String root;
  final IndexQuery<Object?> query;
}

class _Cancel extends _Op {
  const _Cancel(this.target);
  final int target;
}

/// Lado da interface: cria o isolate na primeira chamada e encaminha pedidos/respostas.
class IndexClient {
  IndexClient({this.folders, this.onLost});

  /// O isolate morreu e os índices que estavam nele se foram: é preciso carregá-los de novo.
  final void Function()? onLost;

  /// Calcula, no isolate, o [IndexInfo.folders] (histórico). Precisa ser uma função de nível superior.
  final Map<String, int> Function(StorageIndex idx)? folders;

  Future<SendPort>? _port;
  ReceivePort? _inbox;
  var _next = 0;
  final _calls = <int, (Completer<Object?>, void Function(int, String)?, OnStage?)>{};

  Future<SendPort> _start() {
    final inbox = _inbox = ReceivePort();
    final ready = Completer<SendPort>();
    inbox.listen((msg) {
      switch (msg) {
        case SendPort port:
          ready.complete(port);
        case (int id, int files, String dir):
          _calls[id]?.$2?.call(files, dir);
        case (int id, StageProgress p):
          _calls[id]?.$3?.call(p);
        case (int id, true, Object? value):
          _calls.remove(id)?.$1.complete(value);
        case (int id, false, String error, String stack):
          _calls.remove(id)?.$1.completeError(error, StackTrace.fromString(stack));
        case null: // o isolate morreu: falha o que estava pendente e recria na próxima chamada
          _fail(currentL10n.coreIndexStopped);
          onLost?.call();
      }
    });
    Isolate.spawn(
      _main,
      (inbox.sendPort, folders),
      onExit: inbox.sendPort,
      errorsAreFatal: false,
      debugName: 'storage-index',
    ).then(
      (_) {},
      onError: (Object e) {
        if (!ready.isCompleted) ready.completeError(e);
      },
    );
    return ready.future;
  }

  void _fail(String why) {
    _port = null;
    _inbox?.close();
    _inbox = null;
    final pending = [..._calls.values];
    _calls.clear();
    for (final (c, _, _) in pending) {
      if (!c.isCompleted) c.completeError(StateError(why));
    }
  }

  (int, Future<T>) _call<T>(_Op op, [void Function(int, String)? progress, OnStage? onStage]) {
    final id = _next++;
    final done = Completer<Object?>();
    _calls[id] = (done, progress, onStage);
    (_port ??= _start()).then((p) => p.send((id, op, appLocale)), onError: (Object e) => _fail('$e'));
    return (id, done.future.then((v) => v as T));
  }

  Job<T> _job<T>(_Op op, [void Function(int, String)? progress, OnStage? onStage]) {
    final (id, result) = _call<T>(op, progress, onStage);
    return Job.wrap(
      result,
      onCancel: () {
        _calls.remove(id);
        _port?.then((p) => p.send((-1, _Cancel(id), appLocale)));
      },
    );
  }

  /// Índice salvo de [root] (carregado no isolate), ou null.
  Future<IndexInfo?> load(String root, String dir) => _call<IndexInfo?>(_Load(root, dir)).$2;

  /// Varredura completa; salva em [dir] depois de responder.
  Job<IndexInfo> scan(String root, String? dir, void Function(int, String) progress) =>
      _job(_Scan(root, dir), progress);

  /// Atualização incremental do índice de [root] já carregado. null = nada mudou.
  Job<IndexInfo?> refresh(String root, List<String> dirty, String? dir, void Function(int, String) progress) =>
      _job(_Refresh(root, dirty, dir), progress);

  /// Roda [query] no isolate com o índice de [root]. [query] não pode capturar estado da UI: só valores.
  Job<T> query<T>(String root, IndexQuery<T> query, {Report? onProgress, OnStage? onStage}) =>
      _job(_Query(root, query), onProgress == null ? null : (n, _) => onProgress(n), onStage);

  void dispose() => _fail(currentL10n.coreIndexClosed);
}

// ---------------------------------------------------------------------------------------------
// Lado do isolate.

Future<void> _lastSave = Future.value();

/// Última gravação em disco (consulta: `(_, _) => indexSaved()`).
Future<void> indexSaved() => _lastSave;

void _main((SendPort, Map<String, int> Function(StorageIndex)?) init) {
  final (out, folders) = init;
  final inbox = ReceivePort();
  out.send(inbox.sendPort);
  final server = _Server(out, folders);
  inbox.listen((msg) {
    final (int id, _Op op, Locale locale) = msg as (int, _Op, Locale);
    appLocale = locale; // o isolate não vê a troca de idioma feita na interface
    if (op is _Cancel) return server.cancel(op.target);
    server.handle(id, op);
  });
}

class _Server {
  _Server(this.out, this.folders);
  final SendPort out;
  final Map<String, int> Function(StorageIndex)? folders;
  final indexes = <String, StorageIndex>{};
  final cancels = <int, void Function()>{};

  void cancel(int id) => cancels.remove(id)?.call();

  /// Progresso no máximo a cada 150 ms (mesmo ritmo dos [Job]s).
  void Function(int, String) _progress(int id) {
    var last = DateTime(0);
    return (files, dir) {
      final now = DateTime.now();
      if (now.difference(last).inMilliseconds < 150) return;
      last = now;
      out.send((id, files, dir));
    };
  }

  OnStage _stages(int id) {
    var last = DateTime(0), stage = 0;
    return (p) {
      final now = DateTime.now();
      // O começo e o fim de cada etapa sempre aparecem.
      if (p.stage == stage && p.done < p.total && now.difference(last).inMilliseconds < 150) return;
      last = now;
      stage = p.stage;
      out.send((id, p));
    };
  }

  Future<void> handle(int id, _Op op) async {
    try {
      final value = await _run(id, op);
      out.send((id, true, value));
    } catch (e, st) {
      out.send((id, false, e is JobCancelled ? currentL10n.coreCancelled : '$e', '$st'));
    } finally {
      cancels.remove(id);
    }
  }

  StorageIndex _of(String root) => indexes[root] ?? (throw StateError('Índice não carregado: $root'));

  Future<Object?> _run(int id, _Op op) async {
    switch (op) {
      case _Load(:final root, :final dir):
        final idx = loadIndexSync(root, dir);
        return idx == null ? null : _install(idx, null);
      case _Scan(:final root, :final dir):
        final progress = _progress(id);
        final job = scanIndexJob(root, onProgress: progress);
        cancels[id] = job.cancel;
        return _install(await job.result, dir);
      case _Refresh(:final root, :final dirty, :final dir):
        var stop = false;
        cancels[id] = () => stop = true;
        final progress = _progress(id);
        final old = _of(root);
        final idx = await refreshIndex(old, dirty: dirty, report: (n) => progress(n, root), cancelled: () => stop);
        return identical(idx, old) ? null : _install(idx, dir);
      case _Query(:final root, :final query):
        final progress = _progress(id);
        final ctx = QueryContext._((n) => progress(n, root), _stages(id));
        cancels[id] = ctx._cancel;
        return await query(_of(root), ctx);
      case _Cancel():
        return null;
    }
  }

  /// Instala a geração nova (um índice maior substitui os de dentro) e salva depois de responder.
  IndexInfo _install(StorageIndex idx, String? dir) {
    indexes.removeWhere((r, _) => isWithin(idx.root, r));
    indexes[idx.root] = idx;
    _purge(indexes.values);
    if (dir != null) {
      // Espera um pouco: exclusões e cópias em sequência viram uma gravação só (com 1 milhão de arquivos, cada uma
      // leva quase um segundo e trava as consultas). Se o app fechar antes, a próxima atualização refaz a diferença.
      _lastSave = Future.delayed(const Duration(seconds: 3), () {
        if (!identical(indexes[idx.root], idx)) return; // já há uma geração mais nova
        try {
          saveIndexSync(idx, dir);
        } catch (e) {
          debugPrint('Falha ao salvar o índice: $e');
        }
      });
    }
    return IndexInfo.of(idx, folders: folders?.call(idx) ?? const {});
  }
}
