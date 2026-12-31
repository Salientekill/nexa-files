import 'dart:io';

import 'package:flutter/services.dart';

import 'app_state.dart';
import 'fs.dart';
import 'installed_apk.dart' show installedHere;

const _channel = MethodChannel('nexa/apps');

class AppInfo {
  const AppInfo({
    required this.package,
    required this.label,
    required this.version,
    required this.apk,
    required this.splits,
    required this.size,
    required this.installed,
    required this.updated,
    required this.system,
    required this.launchable,
  });

  final String package;
  final String label;
  final String version;
  final String apk;
  final List<String> splits; // apps distribuídos em partes (App Bundle)
  final int size;
  final DateTime installed;
  final DateTime updated;
  final bool system;
  final bool launchable;

  static AppInfo fromMap(Map m) => AppInfo(
    package: m['package'] as String,
    label: m['label'] as String,
    version: m['version'] as String? ?? '',
    apk: m['apk'] as String,
    splits: List<String>.from(m['splits'] as List? ?? const []),
    size: (m['size'] as num).toInt(),
    installed: DateTime.fromMillisecondsSinceEpoch((m['installed'] as num).toInt()),
    updated: DateTime.fromMillisecondsSinceEpoch((m['updated'] as num).toInt()),
    system: m['system'] as bool? ?? false,
    launchable: m['launchable'] as bool? ?? false,
  );
}

Future<List<AppInfo>> listApps() async {
  final raw = await _channel.invokeListMethod<Map>('list') ?? const [];
  return [for (final m in raw) AppInfo.fromMap(m)]
    ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
}

final Map<String, Future<Uint8List?>> _iconCache = {};

/// Ícone em PNG, carregado uma vez por app.
Future<Uint8List?> appIcon(String package) =>
    _iconCache[package] ??= _channel.invokeMethod<Uint8List>('icon', {'package': package}).catchError((_) => null);

typedef ApkInfo = ({String package, String label, String version, String? installed});

final _apkCache = <String, Future<ApkInfo?>>{};

/// Dados de um .apk (nome, versão, se já está instalado). null se não for um APK válido.
Future<ApkInfo?> apkInfo(String path) => _apkCache[path] ??= () async {
  if (!Platform.isAndroid) return null;
  try {
    final m = await _channel.invokeMapMethod<String, Object?>('apkInfo', {'path': path});
    if (m == null) return null;
    return (
      package: m['package'] as String,
      label: m['label'] as String? ?? '',
      version: m['version'] as String? ?? '',
      installed: m['installed'] as String?,
    );
  } on PlatformException {
    return null;
  }
}();

/// Quais destes pacotes estão instalados agora (só Android).
Future<Set<String>> installedAmong(List<String> packages) async {
  if (packages.isEmpty) return const {};
  final found = await _channel.invokeListMethod<String>('installedAmong', {'packages': packages});
  return {...?found};
}

/// Abre o instalador do Android para o .apk em [path] (só Android).
Future<void> installApk(String path) {
  // Um backup de app é para guardar, e a atualização do próprio Nexa fica na pasta temporária, que se limpa sozinha.
  if (AppState.instance.volumeOf(path) != null && !isWithin(appBackupPath(), path)) installedHere.add(path);
  return _channel.invokeMethod('install', {'path': path});
}

/// Abre um link no navegador (Android: intent; Windows: shell; Linux: xdg-open).
Future<void> openUrl(String url) async {
  if (Platform.isAndroid) {
    await _channel.invokeMethod('openUrl', {'url': url});
  } else if (Platform.isWindows) {
    await Process.run('rundll32', ['url.dll,FileProtocolHandler', url]);
  } else if (Platform.isLinux) {
    await Process.run('xdg-open', [url]);
  }
}

/// Fixa um atalho para [path] na tela inicial (o launcher pede confirmação).
Future<bool> pinShortcut(String path, String label) async =>
    await _channel.invokeMethod<bool>('pinShortcut', {'path': path, 'label': label}) ?? false;

Future<bool> launchApp(String package) async =>
    await _channel.invokeMethod<bool>('launch', {'package': package}) ?? false;

Future<void> openAppDetails(String package) => _channel.invokeMethod('details', {'package': package});

Future<void> uninstallApp(String package) => _channel.invokeMethod('uninstall', {'package': package});

/// Seletor "Usar como" do Android (papel de parede, foto do contato) para uma imagem.
Future<void> setImageAs(String path) => _channel.invokeMethod('setAs', {'path': path});

/// Pacotes que o receiver viu serem removidos (com pastas sobrando) desde a última leitura.
Future<List<String>> takeRemovedApps() async {
  if (!Platform.isAndroid) return const [];
  return await _channel.invokeListMethod<String>('takeRemoved') ?? const [];
}

/// Desinstalados pelo próprio app nesta sessão: a tela de Apps já oferece a limpeza deles.
final uninstalledHere = <String>{};

/// Backups de APK em [dir] (.apk e .apks), mais novos primeiro.
List<FileSystemEntity> listAppBackups(String dir) {
  try {
    final files = Directory(dir).listSync().whereType<File>().where((f) {
      final p = f.path.toLowerCase();
      return p.endsWith('.apk') || p.endsWith('.apks');
    }).toList();
    files.sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
    return files;
  } on FileSystemException {
    return const []; // pasta ainda não criada
  }
}

Future<bool> isAppInstalled(String package) async =>
    await _channel.invokeMethod<bool>('installed', {'package': package}) ?? false;

/// Pastas `Android/{data,media,obb}/pacote` que ainda existem em [storageRoot]. No Android 11+ data e obb
/// de outros apps costumam ser inacessíveis: o que não dá para ver fica de fora, sem erro.
List<String> appLeftoverDirs(String storageRoot, String package) => [
  for (final sub in const ['data', 'media', 'obb'])
    if (_dirExists(joinPath(joinPath(joinPath(storageRoot, 'Android'), sub), package)))
      joinPath(joinPath(joinPath(storageRoot, 'Android'), sub), package),
];

bool _dirExists(String path) {
  try {
    return Directory(path).existsSync();
  } on FileSystemException {
    return false;
  }
}

/// Nome de arquivo seguro: "WhatsApp 2.24.1" -> "WhatsApp_2.24.1".
String backupName(AppInfo app) {
  final base = '${app.label}_${app.version}'.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '').replaceAll(' ', '_');
  return base.isEmpty ? app.package : base;
}

/// Armazenamento principal (onde ficam Download e Android/data).
String primaryStorage() {
  final app = AppState.instance;
  return app.volumes.isNotEmpty ? app.volumes.first.path : app.home;
}

/// Pasta padrão dos backups de APK.
String defaultAppBackupDir() => joinPath(joinPath(primaryStorage(), 'Download'), 'Nexa Files Apps');

/// Pasta dos backups: a das Configurações, se ainda existir; senão a padrão.
String appBackupPath() => configuredDir(AppState.instance.settings.appBackupDir, defaultAppBackupDir());

/// [appBackupPath], criada se preciso.
Future<String> backupDir() async {
  final dir = appBackupPath();
  await Directory(dir).create(recursive: true);
  return dir;
}

/// Copia o APK para [dir]. Retorna o caminho do .apk (app simples) ou a lista de partes
/// a compactar num .apks (app em partes — instalável com SAI/Split APKs Installer).
Future<({String? apk, List<String> parts, String target})> planBackup(AppInfo app, String dir) async {
  if (app.splits.isEmpty) {
    final target = await uniquePath(dir, '${backupName(app)}.apk');
    await File(app.apk).copy(target);
    return (apk: target, parts: const <String>[], target: target);
  }
  final target = await uniquePath(dir, '${backupName(app)}.apks');
  return (apk: null, parts: [app.apk, ...app.splits], target: target);
}
