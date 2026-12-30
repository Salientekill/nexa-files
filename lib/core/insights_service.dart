import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'file_memo.dart';
import 'platform_bridge.dart';
import 'analysis.dart';
import 'app_state.dart';
import 'apps.dart';
import 'fs.dart';
import '../l10n/l10n.dart';
import 'insights.dart';
import 'jobs.dart';
import 'space_notice.dart';
import 'storage_index.dart';
import 'storage_index_service.dart';

/// Pastas de cache fora do índice e apps instalados, pacote -> nome (restos de apps desinstalados e
/// pastas de apps).
Future<(List<String>, Map<String, String>)> junkInputs() async {
  // No Windows, a pasta temporária do sistema: a do app fica dentro dela.
  final temps = [(Platform.isWindows ? await getTemporaryDirectory() : await appTempDir()).path];
  final apps = Platform.isAndroid
      ? await listApps()
            .then((a) => {for (final x in a) x.package: x.label})
            .catchError((Object _) => <String, String>{})
      : <String, String>{};
  return (temps, apps);
}

/// Recomendações da Análise, calculadas uma vez por geração do índice (cada atualização cria um
/// [IndexInfo] novo; a identidade dele é a geração). O cálculo e as listas completas ficam no isolate
/// do índice; aqui chegam só os resumos (totais e os 3 primeiros de cada card).
class InsightsService extends ChangeNotifier {
  static final instance = InsightsService();

  String? _root;
  IndexInfo? _idx; // geração pedida
  IndexInfo? _doneIdx; // geração de [_insights]
  Insights? _insights;
  Job<Insights>? _job;
  List<AnalysisItem> _apks = const [];
  List<AnalysisItem> _trash = const [];
  (String, IndexInfo?, List<AnalysisItem>)? _dupes; // raiz, geração e cópias extras conferidas
  var _freeableAsk = 0; // descarta respostas de pedidos antigos do total

  /// Visíveis, maiores primeiro (vazio até o primeiro cálculo).
  List<Recommendation> recommendations = const [];

  /// Soma sem repetir arquivos (ver [freeableTotal]).
  int freeable = 0;

  bool get computing => _job != null;
  bool get ready => _insights != null;

  /// Último cálculo (recentes e pastas de apps saem daqui); null até o primeiro.
  Insights? get insights => _insights;

  /// Pede as recomendações de [root]; só recalcula quando o índice mudou. Pode ser chamado no build.
  void update(String root, IndexInfo idx) {
    if (root == _root && identical(idx, _idx)) return;
    if (root != _root) {
      _insights = null;
      _doneIdx = null;
      recommendations = const [];
      freeable = 0;
    }
    _root = root;
    _idx = idx;
    _job?.cancel();
    _job = null;
    unawaited(_compute(root, idx));
  }

  /// A limpeza e a lixeira mexem em arquivos que o índice não guarda: atualiza-o e, se nada mudou nele, refaz só os
  /// cards.
  Future<void> recheck(String root) async {
    final before = _idx;
    final now = await StorageIndexService.instance.refresh(root);
    if (root != _root || before == null || !identical(before, now)) return; // a tela já pede com o índice novo
    _idx = null;
    update(root, now);
  }

  /// A lixeira mudou (ela fica fora do índice).
  Future<void> trashChanged() async {
    final root = _root;
    if (root == null) return;
    final items = await _trashItems(root);
    if (root != _root) return;
    _trash = items;
    _rebuild();
  }

  /// A tela de duplicados conferiu o conteúdo: o card passa a mostrar o valor real.
  void confirmDuplicates(String root, List<AnalysisItem> dupes) {
    _dupes = (root, StorageIndexService.instance.indexFor(root), planDuplicateRemoval(dupes));
    _rebuild();
  }

  Future<void> _compute(String root, IndexInfo idx) async {
    Job<Insights>? job;
    try {
      final (temps, apps) = await junkInputs();
      if (!identical(idx, _idx)) return;
      job = _job = StorageIndexService.instance.queryJob(root, insightsQuery(root, temps, apps));
      notifyListeners();
      final insights = await job.result;
      if (!identical(idx, _idx)) return;
      _insights = insights;
      _doneIdx = idx;
      _trash = await _trashItems(root);
      _rebuild();
      final apks = await installedApks(insights.apkFiles);
      if (identical(idx, _idx)) {
        _apks = apks;
        _rebuild();
      }
    } on JobCancelled {
      // Uma geração mais nova assumiu.
    } catch (e) {
      debugPrint('Falha ao calcular as recomendações: $e');
    } finally {
      if (job != null && identical(_job, job)) {
        _job = null;
        notifyListeners();
      }
    }
  }

  void _rebuild() {
    final insights = _insights;
    final root = _root;
    if (insights == null || root == null) return;
    final d = _dupes;
    final confirmed = d != null && d.$1 == root && identical(d.$2, _doneIdx) ? d.$3 : null;
    recommendations = ranked([
      for (final r in insights.recommendations)
        if (r.kind == RecKind.duplicates && confirmed != null) Recommendation(RecKind.duplicates, confirmed) else r,
      Recommendation(RecKind.installedApks, _apks),
      Recommendation(RecKind.trash, _trash),
    ]);
    final extras = [...?confirmed, ..._apks, ..._trash];
    freeable = insights.freeable + freeableTotal(extras, const []); // provisório, até o isolate somar sem repetir
    _tellNotice();
    notifyListeners();
    if (extras.isEmpty) return;
    final ask = ++_freeableAsk;
    StorageIndexService.instance.query(root, _freeableQuery(root, extras)).then((total) {
      if (total == null || ask != _freeableAsk || root != _root) return;
      freeable = total;
      _tellNotice();
      notifyListeners();
    }, onError: (Object e) => debugPrint('Falha ao somar o total a liberar: $e'));
  }

  /// O aviso de espaço diz os três maiores motivos, com as mesmas palavras dos cartões.
  void _tellNotice() {
    final l = currentL10n;
    final names = [
      for (final r in recommendations.take(3))
        switch (r.kind) {
          RecKind.junk => l.analysisRecJunk,
          RecKind.duplicates => l.analysisToolDuplicates,
          RecKind.large => l.analysisToolLarge,
          RecKind.videos => l.analysisRecVideos,
          RecKind.oldDownloads => l.analysisRecOldDownloads,
          RecKind.installedApks => l.analysisRecInstalledApks,
          RecKind.screenshots => l.analysisRecScreenshots,
          RecKind.messengers => l.analysisRecMessengers,
          RecKind.oldFiles => l.analysisRecOldFiles,
          RecKind.trash => l.analysisRecTrash,
        },
    ];
    // "Vídeos grandes" vira "vídeos grandes" no meio da frase; "APKs" fica.
    String low(String s) => s.length > 1 && s[1] == s[1].toUpperCase() ? s : s[0].toLowerCase() + s.substring(1);
    SpaceNotice.found(freeable, names.map(low).join(', '));
  }

  static Future<List<AnalysisItem>> _trashItems(String root) async {
    try {
      final items = await AppState.instance.trash.list();
      return [
        for (final t in items)
          if (isWithin(root, t.originalPath))
            AnalysisItem(path: t.storedPath, size: t.size, isDir: t.isDir, modified: t.deletedAt, label: t.name),
      ];
    } on FileSystemException catch (e) {
      debugPrint('Lixeira ilegível: $e');
      return const [];
    }
  }

  /// .apk cujo app já está instalado (só Android; os 300 maiores, para não pesar no canal nativo).
  static Future<List<AnalysisItem>> installedApks(
    List<AnalysisItem> apks, {
    void Function(int done)? onProgress,
  }) async {
    if (!Platform.isAndroid) return const [];
    final out = <AnalysisItem>[];
    final todo = apks.take(300).toList();
    final memo = FileMemo.open(StorageIndexService.instance.storeDir, 'apks'); // caminho -> pacote
    const batch = 4; // igual a AppsBridge.apkReaders
    for (var i = 0; i < todo.length; i += batch) {
      final part = todo.sublist(i, min(i + batch, todo.length));
      // Um APK quebrado ou em um cartão lento não pode prender a lista inteira.
      final packages = await Future.wait([
        for (final a in part) _packageOf(a.path, memo).timeout(const Duration(seconds: 10), onTimeout: () => null),
      ]);
      // Instalado ou não é sempre perguntado na hora: muda sem o arquivo mudar.
      final installed = await installedAmong([...packages.nonNulls]);
      for (final (k, a) in part.indexed) {
        if (installed.contains(packages[k])) out.add(a);
      }
      onProgress?.call(i + part.length);
    }
    memo.save();
    return out;
  }

  static Future<String?> _packageOf(String path, FileMemo memo) async {
    final have = memo.peek<String>(path);
    if (have != null) return have.$1;
    final stat = File(path).statSync();
    final package = (await apkInfo(path))?.package;
    if (package != null) memo.put(path, package, size: stat.size, modified: stat.modified);
    return package;
  }
}

// Nível superior: a closure vai para o isolate do índice e só leva estes valores.
int? Function(StorageIndex) _freeableQuery(String root, List<AnalysisItem> extras) =>
    (idx) => freeableWith(idx, root, extras);
