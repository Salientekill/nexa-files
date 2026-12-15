import 'dart:async';

import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import 'analysis.dart';
import 'duplicates.dart';
import 'file_kinds.dart';
import 'fs.dart';
import 'index_isolate.dart';
import 'job_builders.dart';
import 'jobs.dart';
import 'perf_log.dart';
import 'similar_images.dart';
import 'storage_history.dart';
import 'storage_index.dart';

export 'index_isolate.dart' show IndexInfo, ItemsChunk, NodeSummary, QueryContext, IndexQuery;

/// Dono único dos índices de armazenamento (um por raiz). Os índices moram no isolate do índice;
/// aqui ficam só os metadados ([IndexInfo]). Carrega o salvo na hora, varre quando não há nenhum e
/// atualiza em segundo plano o que ficou velho ou foi alterado pelo app.
class StorageIndexService extends ChangeNotifier {
  StorageIndexService({this.staleAfter = const Duration(minutes: 5)});

  static final instance = StorageIndexService();

  /// Onde salvar os índices (a UI passa o diretório de suporte do app; null = não salva).
  String? storeDir;

  /// Raízes dos volumes: uma pasta dentro de um volume já indexado usa o índice do volume.
  List<String> Function() volumeRoots = () => const [];

  /// Chamado a cada varredura/atualização concluída (ex.: grava o histórico de uso).
  void Function(IndexInfo info)? onIndexed;

  /// Idade a partir da qual abrir uma tela dispara uma atualização incremental em segundo plano.
  final Duration staleAfter;

  late final _client = IndexClient(folders: historyFolders, onLost: _lost);
  final _indexes = <String, IndexInfo>{};
  final _pending = <String, Future<IndexInfo>>{};
  final _full = <String>{}; // raízes em [_pending] com varredura completa
  final _dirty = <String>{};
  Future<void> _tail = Future.value();
  Job<IndexInfo?>? _job;
  String? _busyRoot;
  Timer? _dirtyTimer;

  /// Última gravação em disco (feita no isolate do índice, depois de responder).
  Future<void> saved = Future.value();

  /// Arquivos vistos na varredura em andamento e a pasta atual.
  int scanned = 0;
  String currentDir = '';

  /// Índice carregado que cobre [path] (o de raiz mais próxima), se houver.
  IndexInfo? indexFor(String path) {
    IndexInfo? best;
    for (final i in _indexes.values) {
      if (i.covers(path) && (best == null || i.root.length > best.root.length)) best = i;
    }
    return best;
  }

  DateTime? lastScan(String path) => indexFor(path)?.scannedAt;

  /// Há varredura/atualização rodando sobre [path] (ou sobre uma pasta que o contém).
  bool isBusy(String path) => _busyRoot != null && (isWithin(_busyRoot!, path) || isWithin(path, _busyRoot!));

  /// Índice que cobre [path]: o da memória, o salvo (do volume ou da própria pasta) ou uma varredura nova.
  Future<IndexInfo> ensureLoaded(String path) {
    final have = indexFor(path);
    if (have != null) {
      _maybeRefresh(have);
      return Future.value(have);
    }
    // Bloco (não "=>"): remove() devolve o próprio futuro, e whenComplete esperaria por ele mesmo.
    return _pending[path] ??= _load(path).whenComplete(() {
      _pending.remove(path);
    });
  }

  Future<IndexInfo> _load(String path) async => await _loadSaved(path) ?? await _run(path, () => _scan(path));

  Job<IndexInfo> _scan(String root) => _client.scan(root, storeDir, _progress);

  /// Só carrega o índice salvo, sem varrer (ex.: a aba Análise mostra números sem iniciar uma varredura).
  Future<void> preload(String path) async {
    if (indexFor(path) == null && !_pending.containsKey(path)) await _loadSaved(path);
  }

  Future<IndexInfo?> _loadSaved(String path) async {
    final dir = storeDir;
    if (dir == null) return null;
    final volume = volumeRoots().where((v) => isWithin(v, path)).firstOrNull;
    for (final root in {?volume, path}) {
      final info = await _client.load(root, dir).catchError((Object e) {
        debugPrint('Índice ilegível ($root): $e');
        return null;
      });
      if (info != null && info.covers(path)) {
        _install(info);
        notifyListeners();
        _maybeRefresh(info);
        return info;
      }
    }
    return null;
  }

  /// O isolate do índice caiu: o próximo pedido carrega o salvo (ou varre) num novo.
  void _lost() {
    _indexes.clear();
    notifyListeners();
  }

  void _install(IndexInfo info) {
    _indexes.removeWhere((r, _) => isWithin(info.root, r)); // um índice maior substitui os de dentro
    _indexes[info.root] = info;
  }

  /// Atualiza o índice que cobre [path]: incremental (só pastas alteradas) ou varredura completa.
  Future<IndexInfo> refresh(String path, {bool incremental = true}) {
    final old = indexFor(path);
    if (old == null) {
      return incremental ? ensureLoaded(path) : _run(path, () => _scan(path));
    }
    final root = old.root;
    final running = _pending[root];
    if (running != null) {
      if (incremental || _full.contains(root)) return running;
      // Pediu para analisar tudo no meio de uma atualização rápida: faz isso em seguida.
      return running.then((_) {}, onError: (_) {}).then((_) => refresh(path, incremental: false));
    }
    final dirty = _dirty.where(old.covers).toList();
    _dirty.removeAll(dirty);
    if (!incremental) _full.add(root);
    final f = _run<IndexInfo?>(
      root,
      () => incremental ? _client.refresh(root, dirty, storeDir, _progress) : _scan(root),
    );
    void finished() {
      _pending.remove(root);
      _full.remove(root);
    }

    return _pending[root] = f.then(
      (info) {
        finished();
        _maybeRefresh(info, onlyDirty: true); // o app alterou mais alguma coisa enquanto isso
        return info;
      },
      onError: (Object e, StackTrace st) {
        finished();
        _dirty.addAll(dirty); // tenta de novo na próxima
        Error.throwWithStackTrace(e, st);
      },
    );
  }

  Future<IndexInfo> fullRescan(String path) => refresh(path, incremental: false);

  /// O app alterou [paths] (excluir, mover, copiar, extrair): a próxima tela os atualiza.
  void markDirty(Iterable<String> paths) {
    _dirty.addAll(paths);
    _dirtyTimer?.cancel();
    _dirtyTimer = Timer(const Duration(seconds: 2), () {
      for (final idx in _indexes.values.toList()) {
        _maybeRefresh(idx, onlyDirty: true);
      }
    });
  }

  /// Para a varredura em andamento (a próxima tela recomeça).
  void cancel() => _job?.cancel();

  /// Atualiza em segundo plano se o app alterou algo dentro dele ou (sem [onlyDirty]) se envelheceu.
  void _maybeRefresh(IndexInfo idx, {bool onlyDirty = false}) {
    if (_pending.containsKey(idx.root)) return;
    final dirty = _dirty.any(idx.covers);
    if (!dirty && (onlyDirty || DateTime.now().difference(idx.scannedAt) < staleAfter)) return;
    unawaited(refresh(idx.root).then((_) {}, onError: (Object e) => debugPrint('Falha ao atualizar o índice: $e')));
  }

  void _progress(int files, String dir) {
    scanned = files;
    currentDir = dir;
    // No máximo ~4 reconstruções por segundo das telas que ouvem.
    final now = DateTime.now();
    if (now.difference(_lastNotify) < const Duration(milliseconds: 250)) return;
    _lastNotify = now;
    notifyListeners();
  }

  var _lastNotify = DateTime(0);

  /// Um trabalho por vez: varreduras simultâneas só disputariam o mesmo disco.
  Future<IndexInfo> _run<T extends IndexInfo?>(String root, Job<T> Function() start) {
    final f = _tail.then((_) async {
      final job = _job = start();
      _busyRoot = root;
      scanned = 0;
      currentDir = root;
      notifyListeners();
      try {
        final found = await job.result;
        final info = found ?? _indexes[root] ?? (throw StateError(currentL10n.coreIndexStopped));
        if (found == null) info.scannedAt = DateTime.now();
        if (found != null) _install(found);
        onIndexed?.call(info);
        if (found != null && storeDir != null) {
          saved = _client.query(info.root, _waitSaved).result.catchError((Object _) {});
        }
        return info;
      } finally {
        _job = null;
        _busyRoot = null;
        notifyListeners();
      }
    });
    _tail = f.then((_) {}, onError: (_) {});
    return f;
  }

  /// Roda [query] no isolate do índice que cobre [path] (carrega/varre antes, se preciso).
  /// [query] não pode capturar estado da UI (State, AppState): só valores simples.
  Job<T> queryJob<T>(String path, IndexQuery<T> query, {Report? onProgress, OnStage? onStage}) {
    Job<T>? inner;
    var cancelled = false;
    void tick() => onProgress?.call(scanned);
    if (onProgress != null) addListener(tick);
    final sw = Stopwatch()..start();
    final work = ensureLoaded(path)
        .then((info) {
          if (cancelled) throw const JobCancelled();
          return (inner = _client.query(info.root, query, onProgress: onProgress, onStage: onStage)).result;
        })
        .whenComplete(() {
          removeListener(tick);
          if (sw.elapsedMilliseconds >= 1000) PerfLog.instance.log('consulta ao índice: ${sw.elapsedMilliseconds}ms');
        });
    return Job.wrap(
      work,
      onCancel: () {
        cancelled = true;
        inner?.cancel();
        removeListener(tick);
      },
    );
  }

  Future<T> query<T>(String path, T Function(StorageIndex idx) query) => queryJob(path, _plain(query)).result;

  final _watched = <String, (IndexInfo, Object?)>{};
  final _wanted = <String>{};
  static const _maxWatched = 500;

  /// Resultado (pequeno) de [query] sobre o índice que cobre [path], na geração atual. Síncrono para
  /// o build: pede ao isolate quando falta (avisa os ouvintes ao chegar) e até lá devolve o da
  /// geração anterior, ou null. [key] identifica a consulta (inclua os parâmetros).
  T? watch<T>(String key, String path, T Function(StorageIndex idx) query) {
    final info = indexFor(path);
    if (info == null) return null;
    final have = _watched[key];
    if ((have == null || !identical(have.$1, info)) && _wanted.add(key)) {
      this
          .query(path, query)
          .then<void>(
            (v) {
              // Uma entrada por pasta visitada: sem teto, uma sessão longa só cresceria.
              if (_watched.length >= _maxWatched) _watched.remove(_watched.keys.first);
              _watched[key] = (info, v);
            },
            onError: (Object e) {
              debugPrint('Consulta "$key" falhou: $e');
              _watched[key] = (info, have?.$2); // não repete na mesma geração
            },
          )
          .whenComplete(() {
            _wanted.remove(key);
            notifyListeners();
          });
    }
    return have?.$2 as T?;
  }

  /// Totais de [path] (ver [watch]); os da raiz do índice já vêm com ele.
  NodeSummary? summaryOf(String path) {
    final info = indexFor(path);
    if (info == null) return null;
    return info.root == path ? info.summary : watch('summary:$path', path, _summaryQuery(path));
  }

  /// Encerra o isolate do índice (testes).
  @override
  void dispose() {
    _client.dispose();
    super.dispose();
  }
}

// Funções de nível superior: a closure enviada ao isolate só leva o que recebeu (nada de `this`).
Future<void> _waitSaved(StorageIndex _, QueryContext _) => indexSaved();

IndexQuery<T> _plain<T>(T Function(StorageIndex idx) f) =>
    (idx, _) => f(idx);

NodeSummary Function(StorageIndex) _summaryQuery(String path) => (idx) {
  final node = idx.nodeAt(path);
  return node == null ? const NodeSummary() : NodeSummary.of(node);
};

/// Consulta ao índice com a cara de um [Job]: espera carregar/varrer (com progresso) e roda [query].
Job<T> indexJob<T>(String path, T Function(StorageIndex idx) query, OnProgress onProgress) =>
    StorageIndexService.instance.queryJob(path, _plain(query), onProgress: onProgress);

/// Página de uma lista do índice. [key] identifica a lista (com os filtros): as páginas seguintes
/// reaproveitam a lista já montada no isolate enquanto o índice não muda.
Job<ItemsChunk> indexPageJob(
  String path,
  String key,
  Iterable<AnalysisItem> Function(StorageIndex idx) build,
  int offset,
  int limit,
  OnProgress onProgress, {
  ItemSort? sort,
}) => indexJob(path, (idx) => pageOf(idx, key, build, offset, limit, sort: sort), onProgress);

/// Duplicados: candidatos de mesmo tamanho vêm do índice e os hashes rodam em isolates criados pelo do índice; só o
/// resultado (grupos de cópias) chega à interface.
Job<List<AnalysisItem>> indexDuplicatesJob(String path, OnProgress onProgress, OnStage onStage) => StorageIndexService
    .instance
    .queryJob(path, _duplicates(path, StorageIndexService.instance.storeDir), onProgress: onProgress, onStage: onStage);

IndexQuery<List<AnalysisItem>> _duplicates(String path, String? memoDir) => (idx, ctx) {
  final files = idx.sizeGroups(path, minBytes: dupeMinBytes).expand((g) => g).where((f) => !isPendingOrTrashed(f.path));
  final job = duplicatesJob(files, onStage: ctx.stage, memoDir: memoDir);
  ctx.onCancel(job.cancel);
  return job.result;
};

/// Imagens semelhantes: a lista de imagens (mais novas primeiro, sem pastas .nomedia) vem do índice.
Job<List<AnalysisItem>> indexSimilarImagesJob(String path, OnProgress onProgress, OnStage onStage) {
  final images = StorageIndexService.instance.queryJob(path, _images(path), onProgress: onProgress);
  return similarImagesJob(images, onStage: onStage, memoDir: StorageIndexService.instance.storeDir);
}

IndexQuery<List<AnalysisItem>> _images(String path) =>
    (idx, _) => [
      for (final i in idx.filesOfKind(path, FileKind.image, skipNomedia: true))
        if (!isPendingOrTrashed(i.path)) i,
    ];
