import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('nexa/apps');

enum AppStorageAccess { granted, denied, unsupported, notAndroid }

/// Espaço de um app como em Configurações > Apps. [data] já vem sem o cache (o Android soma os dois).
class AppStorageInfo {
  const AppStorageInfo({
    required this.package,
    required this.label,
    required this.system,
    required this.app,
    required this.data,
    required this.cache,
    this.externalCache,
  });

  final String package;
  final String label;
  final bool system;
  final int app;
  final int data;
  final int cache;
  final int? externalCache; // Android 12+

  int get total => app + data + cache;

  static AppStorageInfo fromMap(Map m) {
    final cache = (m['cache'] as num? ?? 0).toInt();
    final rawData = (m['data'] as num? ?? 0).toInt();
    return AppStorageInfo(
      package: m['package'] as String,
      label: m['label'] as String? ?? m['package'] as String,
      system: m['system'] as bool? ?? false,
      app: (m['app'] as num? ?? 0).toInt(),
      data: rawData > cache ? rawData - cache : 0, // dataBytes do Android inclui o cache
      cache: cache,
      externalCache: (m['externalCache'] as num?)?.toInt(),
    );
  }
}

/// Sem Acesso ao uso, o Android recusa a leitura (ou a permissão foi revogada no meio).
class AppStorageDenied implements Exception {
  const AppStorageDenied();
}

enum AppStorageSort { total, data, cache, name }

/// Nova lista ordenada (maiores primeiro; nome em ordem alfabética).
List<AppStorageInfo> sortAppStorage(Iterable<AppStorageInfo> apps, AppStorageSort sort) {
  int byName(AppStorageInfo a, AppStorageInfo b) => a.label.toLowerCase().compareTo(b.label.toLowerCase());
  int Function(AppStorageInfo) key = switch (sort) {
    AppStorageSort.total => (a) => a.total,
    AppStorageSort.data => (a) => a.data,
    AppStorageSort.cache => (a) => a.cache,
    AppStorageSort.name => (_) => 0,
  };
  return apps.toList()..sort((a, b) {
    final c = key(b).compareTo(key(a));
    return c != 0 ? c : byName(a, b);
  });
}

/// Lê a resposta do canal: lança [AppStorageDenied] sem permissão; vazio se o Android não suporta.
List<AppStorageInfo> parseAppStorage(Map raw) {
  if (raw['denied'] == true) throw const AppStorageDenied();
  return [for (final m in raw['apps'] as List? ?? const []) AppStorageInfo.fromMap(m as Map)];
}

Future<AppStorageAccess> appStorageAccess() async {
  if (!Platform.isAndroid) return AppStorageAccess.notAndroid;
  final s = await _channel.invokeMethod<String>('storageAccess');
  return AppStorageAccess.values.firstWhere((a) => a.name == s, orElse: () => AppStorageAccess.denied);
}

/// Abre "Acesso ao uso" nas configurações (direto no Nexa quando o aparelho aceita).
Future<void> openUsageAccessSettings() => _channel.invokeMethod('usageAccessSettings');

Future<List<AppStorageInfo>> appStorageStats() async =>
    parseAppStorage(await _channel.invokeMapMethod<String, Object?>('storageStats') ?? const {});

typedef AppStorageSummary = ({int total, List<AppStorageInfo> top});

/// Resumo para a Análise: total de todos os apps e os 3 maiores. null sem permissão ou fora do Android 8+.
Future<AppStorageSummary?> appStorageSummary() async {
  try {
    if (await appStorageAccess() != AppStorageAccess.granted) return null;
    return summarizeAppStorage(await appStorageStats());
  } on AppStorageDenied {
    return null;
  } on PlatformException {
    return null;
  }
}

AppStorageSummary summarizeAppStorage(List<AppStorageInfo> apps) =>
    (total: apps.fold(0, (s, a) => s + a.total), top: sortAppStorage(apps, AppStorageSort.total).take(3).toList());
