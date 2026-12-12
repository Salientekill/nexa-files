import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'analysis.dart';
import 'app_state.dart';
import 'apps.dart';
import 'fs.dart';
import 'insights.dart';
import 'jobs.dart';
import 'storage_index.dart';
import 'storage_index_service.dart';

/// Pastas de cache fora do índice e apps instalados, pacote -> nome (restos de apps desinstalados e
/// pastas de apps).
Future<(List<String>, Map<String, String>)> junkInputs() async {
  final temps = <String>[
    (await getTemporaryDirectory()).path, // cache do próprio app
    if (Platform.isWindows && Platform.environment['TEMP'] != null) Platform.environment['TEMP']!,
  ];
  final apps = Platform.isAndroid
      ? await listApps()
            .then((a) => {for (final x in a) x.package: x.label})
            .catchError((Object _) => <String, String>{})
      : <String, String>{};
  return (temps, apps);
}

/// Recomendações da Análise, calculadas uma vez por geração do índice (cada atualização cria um
/// [StorageIndex] novo; a identidade dele é a geração).
class InsightsService extends ChangeNotifier {
  static final instance = InsightsService();

  String? _root;
  StorageIndex? _idx; // geração pedida
  StorageIndex? _doneIdx; // geração de [_insights]
  Insights? _insights;
  Job<Insights>? _job;
  List<AnalysisItem> _apks = const [];
  List<AnalysisItem> _trash = const [];
  (String, StorageIndex?, List<AnalysisItem>)? _dupes; // raiz, geração e cópias extras conferidas

  /// Visíveis, maiores primeiro (vazio até o primeiro cálculo).
  List<Recommendation> recommendations = const [];

  /// Soma sem repetir arquivos (ver [freeableBytes]).
  int freeable = 0;

  bool get computing => _job != null;
  bool get ready => _insights != null;

  /// Último cálculo (recentes e pastas de apps saem daqui); null até o primeiro.
  Insights? get insights => _insights;

  /// Pede as recomendações de [root]; só recalcula quando o índice mudou. Pode ser chamado no build.
  void update(String root, StorageIndex idx) {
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

  /// Resultado da limpeza já calculado para este índice (a tela de limpeza evita varrer de novo).
  List<JunkGroup>? junkFor(String root, StorageIndex? idx) =>
      root == _root && idx != null && identical(idx, _doneIdx) ? _insights?.junk : null;

  /// A tela de duplicados conferiu o conteúdo: o card passa a mostrar o valor real.
  void confirmDuplicates(String root, List<AnalysisItem> dupes) {
    _dupes = (root, StorageIndexService.instance.indexFor(root), planDuplicateRemoval(dupes));
    _rebuild();
  }

  Future<void> _compute(String root, StorageIndex idx) async {
    Job<Insights>? job;
    try {
      final (temps, apps) = await junkInputs();
      if (!identical(idx, _idx)) return;
      job = _job = insightsJob(idx, root, temps, apps);
      notifyListeners();
      final insights = await job.result;
      if (!identical(idx, _idx)) return;
      _insights = insights;
      _doneIdx = idx;
      _trash = await _trashItems(root);
      _rebuild();
      final apks = await _installedApks(insights.apkFiles);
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
    if (insights == null) return;
    final d = _dupes;
    final confirmed = d != null && d.$1 == _root && identical(d.$2, _doneIdx) ? d.$3 : null;
    recommendations = ranked([
      for (final r in insights.recommendations)
        if (r.kind == RecKind.duplicates && confirmed != null) Recommendation(RecKind.duplicates, confirmed) else r,
      Recommendation(RecKind.installedApks, _apks),
      Recommendation(RecKind.trash, _trash),
    ]);
    freeable = freeableBytes(recommendations);
    notifyListeners();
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
  static Future<List<AnalysisItem>> _installedApks(List<AnalysisItem> apks) async {
    if (!Platform.isAndroid) return const [];
    final out = <AnalysisItem>[];
    for (final a in apks.take(300)) {
      if ((await apkInfo(a.path))?.installed != null) out.add(a);
    }
    return out;
  }
}
