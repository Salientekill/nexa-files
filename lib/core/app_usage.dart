import 'package:flutter/services.dart';

import 'app_storage.dart';
import 'apps.dart';

const _channel = MethodChannel('nexa/apps');

const unusedAfter = Duration(days: 90);

/// Um app parado. [last] null: o Android não tem registro de ele ter sido aberto.
typedef UnusedApp = ({AppInfo app, DateTime? last, int size});

/// O que o Android sabe do uso: a última vez de cada app e os que trabalham sem ser abertos (teclado, tela inicial,
/// acessibilidade). null sem a permissão "Acesso ao uso".
typedef AppUsage = ({Map<String, DateTime> last, Set<String> working});

Future<AppUsage?> appUsage() async {
  final m = await _channel.invokeMapMethod<String, Object?>('lastUsed');
  if (m == null || m['denied'] == true) return null;
  return (
    last: {
      for (final e in (m['last'] as Map? ?? const {}).entries)
        '${e.key}': DateTime.fromMillisecondsSinceEpoch((e.value as num).toInt()),
    },
    working: {for (final p in m['working'] as List? ?? const []) '$p'},
  );
}

/// Os apps que a pessoa instalou e não abre há [unusedAfter], maiores primeiro. Os instalados ou atualizados há pouco e
/// os que não têm tela para abrir ficam de fora: não dá para dizer que foram esquecidos.
List<UnusedApp> unusedApps(
  List<AppInfo> apps,
  AppUsage usage,
  List<AppStorageInfo> sizes, {
  required String self,
  DateTime? now,
}) {
  final limit = (now ?? DateTime.now()).subtract(unusedAfter);
  final total = {for (final s in sizes) s.package: s.total};
  return [
    for (final a in apps)
      if (!a.system &&
          a.launchable &&
          a.package != self &&
          !usage.working.contains(a.package) &&
          a.installed.isBefore(limit) &&
          (usage.last[a.package]?.isBefore(limit) ?? true))
        (app: a, last: usage.last[a.package], size: total[a.package] ?? a.size),
  ]..sort((a, b) => b.size.compareTo(a.size));
}

/// O registro do Android vai até uns dois anos: sem registro, só um app instalado há menos de um ano foi mesmo "nunca
/// aberto".
bool neverOpened(UnusedApp u, DateTime now) =>
    u.last == null && now.difference(u.app.installed) < const Duration(days: 365);
