import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import 'analysis.dart';
import 'fs.dart';
import 'job_builders.dart';
import 'jobs.dart';
import 'perf_log.dart';
import 'storage_index.dart';

/// Dono único dos índices de armazenamento (um por raiz). Carrega o salvo na hora, varre quando não
/// há nenhum e atualiza em segundo plano o que ficou velho ou foi alterado pelo app.
class StorageIndexService extends ChangeNotifier {
  StorageIndexService({this.staleAfter = const Duration(minutes: 5)});

  static final instance = StorageIndexService();

  /// Onde salvar os índices (a UI passa o diretório de suporte do app; null = não salva).
  String? storeDir;

  /// Raízes dos volumes: uma pasta dentro de um volume já indexado usa o índice do volume.
  List<String> Function() volumeRoots = () => const [];

  /// Chamado a cada varredura/atualização concluída (ex.: grava o histórico de uso).
  void Function(StorageIndex idx)? onIndexed;

  /// Idade a partir da qual abrir uma tela dispara uma atualização incremental em segundo plano.
  final Duration staleAfter;

  final _indexes = <String, StorageIndex>{};
  final _pending = <String, Future<StorageIndex>>{};
  final _dirty = <String>{};
  Future<void> _tail = Future.value();
  Job<StorageIndex>? _job;
  String? _busyRoot;
  Timer? _dirtyTimer;

  /// Última gravação em disco (feita sem bloquear quem pediu o índice).
  Future<void> saved = Future.value();

  /// Arquivos vistos na varredura em andamento e a pasta atual.
  int scanned = 0;
  String currentDir = '';

  /// Índice carregado que cobre [path] (o de raiz mais próxima), se houver.
  StorageIndex? indexFor(String path) {
    StorageIndex? best;
    for (final i in _indexes.values) {
      if (i.covers(path) && (best == null || i.root.length > best.root.length)) best = i;
    }
    return best;
  }

  DateTime? lastScan(String path) => indexFor(path)?.scannedAt;

  /// Há varredura/atualização rodando sobre [path] (ou sobre uma pasta que o contém).
  bool isBusy(String path) => _busyRoot != null && (isWithin(_busyRoot!, path) || isWithin(path, _busyRoot!));

  /// Índice que cobre [path]: o da memória, o salvo (do volume ou da própria pasta) ou uma varredura nova.
  Future<StorageIndex> ensureLoaded(String path) {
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

  Future<StorageIndex> _load(String path) async =>
      await _loadSaved(path) ?? await _run(path, () => scanIndexJob(path, onProgress: _progress));

  /// Só carrega o índice salvo, sem varrer (ex.: a aba Análise mostra números sem iniciar uma varredura).
  Future<void> preload(String path) async {
    if (indexFor(path) == null && !_pending.containsKey(path)) await _loadSaved(path);
  }

  Future<StorageIndex?> _loadSaved(String path) async {
    final dir = storeDir;
    if (dir == null) return null;
    final volume = volumeRoots().where((v) => isWithin(v, path)).firstOrNull;
    for (final root in {?volume, path}) {
      final idx = await loadIndex(root, dir).catchError((Object e) {
        debugPrint('Índice ilegível ($root): $e');
        return null;
      });
      if (idx != null && idx.covers(path)) {
        _indexes[idx.root] = idx;
        notifyListeners();
        _maybeRefresh(idx);
        return idx;
      }
    }
    return null;
  }

  /// Atualiza o índice que cobre [path]: incremental (só pastas alteradas) ou varredura completa.
  Future<StorageIndex> refresh(String path, {bool incremental = true}) {
    final old = indexFor(path);
    if (old == null) {
      return incremental ? ensureLoaded(path) : _run(path, () => scanIndexJob(path, onProgress: _progress));
    }
    final root = old.root;
    final running = _pending[root];
    if (running != null) return running;
    final dirty = _dirty.where(old.covers).toList();
    _dirty.removeAll(dirty);
    final f = _run(
      root,
      () => incremental
          ? refreshIndexJob(old, dirty, onProgress: (n) => _progress(n, root))
          : scanIndexJob(root, onProgress: _progress),
    );
    f.catchError((Object _) {
      _dirty.addAll(dirty); // falhou: tenta de novo na próxima
      return old;
    });
    return _pending[root] = f.whenComplete(() {
      _pending.remove(root);
    });
  }

  Future<StorageIndex> fullRescan(String path) => refresh(path, incremental: false);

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
  void _maybeRefresh(StorageIndex idx, {bool onlyDirty = false}) {
    if (_pending.containsKey(idx.root)) return;
    final dirty = _dirty.any(idx.covers);
    if (!dirty && (onlyDirty || DateTime.now().difference(idx.scannedAt) < staleAfter)) return;
    unawaited(refresh(idx.root).then((_) {}, onError: (Object e) => debugPrint('Falha ao atualizar o índice: $e')));
  }

  void _progress(int files, String dir) {
    scanned = files;
    currentDir = dir;
    // Vários isolates mandam progresso: no máximo ~4 reconstruções por segundo das telas que ouvem.
    final now = DateTime.now();
    if (now.difference(_lastNotify) < const Duration(milliseconds: 250)) return;
    _lastNotify = now;
    notifyListeners();
  }

  var _lastNotify = DateTime(0);

  /// Um trabalho por vez: varreduras simultâneas só disputariam o mesmo disco.
  Future<StorageIndex> _run(String root, Job<StorageIndex> Function() start) {
    final f = _tail.then((_) async {
      final job = _job = start();
      _busyRoot = root;
      scanned = 0;
      currentDir = root;
      notifyListeners();
      try {
        final idx = await job.result;
        _indexes.removeWhere((r, _) => isWithin(idx.root, r)); // um índice maior substitui os de dentro
        _indexes[idx.root] = idx;
        onIndexed?.call(idx);
        final dir = storeDir;
        if (dir != null) {
          saved = saveIndex(idx, dir).catchError((Object e) => debugPrint('Falha ao salvar o índice: $e'));
        }
        return idx;
      } finally {
        _job = null;
        _busyRoot = null;
        notifyListeners();
      }
    });
    _tail = f.then((_) {}, onError: (_) {});
    return f;
  }
}

/// Consulta ao índice com a cara de um [Job]: espera carregar/varrer (com progresso) e roda [query].
Job<T> indexJob<T>(String path, T Function(StorageIndex idx) query, OnProgress onProgress) {
  final s = StorageIndexService.instance;
  void tick() => onProgress(s.scanned);
  s.addListener(tick);
  return Job.wrap(
    s.ensureLoaded(path).then((idx) => queryIndex(idx, query)).whenComplete(() => s.removeListener(tick)),
    onCancel: () => s.removeListener(tick),
  );
}

/// Duplicados: candidatos de mesmo tamanho vêm do índice; só eles são lidos para o hash.
Job<List<AnalysisItem>> indexDuplicatesJob(String path, OnProgress onProgress) {
  Job<List<AnalysisItem>>? hashing;
  var cancelled = false;
  final s = StorageIndexService.instance;
  final work = s
      .ensureLoaded(path)
      .then((idx) {
        if (cancelled) throw const JobCancelled();
        return _sizeGroups(idx, path); // closure própria: não leva onProgress (UI) ao isolate
      })
      .then((candidates) {
        if (cancelled) throw const JobCancelled();
        hashing = duplicatesJob(candidates, onProgress);
        return hashing!.result;
      });
  return Job.wrap(
    work,
    onCancel: () {
      cancelled = true;
      hashing?.cancel();
    },
  );
}

/// Roda [query] num isolate. Consultas percorrem o índice inteiro (O(arquivos)) e, com centenas de
/// milhares de arquivos, travariam a thread da interface (que no Android é a principal: ANR).
/// [query] não pode capturar estado da UI (State, AppState): só valores simples.
Future<T> queryIndex<T>(StorageIndex idx, T Function(StorageIndex idx) query) {
  final sw = Stopwatch()..start();
  final result = _runQuery(idx, query);
  // A cópia do índice para o isolate acontece aqui, na thread da interface: vale medir.
  final sendMs = sw.elapsedMilliseconds;
  return result.whenComplete(() {
    if (sendMs >= 50 || sw.elapsedMilliseconds >= 1000) {
      PerfLog.instance.log('consulta ao índice: ${sw.elapsedMilliseconds}ms (envio ${sendMs}ms)');
    }
  });
}

// Função própria: a closure enviada ao isolate só leva [idx] e [query] (nada do contexto de quem chamou).
Future<T> _runQuery<T>(StorageIndex idx, T Function(StorageIndex idx) query) => Isolate.run(() => query(idx));

Future<List<AnalysisItem>> _sizeGroups(StorageIndex idx, String path) =>
    queryIndex(idx, (i) => [for (final g in i.sizeGroups(path)) ...g]);
