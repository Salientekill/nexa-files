import 'dart:ffi';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart';

const _channel = MethodChannel('nexa/platform');

class StorageVolume {
  const StorageVolume({
    required this.path,
    required this.label,
    required this.total,
    required this.free,
    this.removable = false,
  });

  final String path;
  final String label;
  final int total;
  final int free;
  final bool removable;

  int get used => total - free;
  double get usedFraction => total > 0 ? used / total : 0;
}

/// Versão da API do Android (0 fora do Android).
Future<int> androidSdkInt() async {
  if (!Platform.isAndroid) return 0;
  return await _channel.invokeMethod<int>('sdkInt') ?? 0;
}

/// Pede ao Android para reindexar arquivos alterados (galeria, players de música…).
Future<void> scanMedia(Iterable<String> paths) async {
  if (!Platform.isAndroid || paths.isEmpty) return;
  try {
    await _channel.invokeMethod('scanMedia', {'paths': paths.toList()});
  } on PlatformException {
    // Reindexação é cosmética; falhar aqui não pode interromper a operação de arquivo.
  }
}

/// Pasta temporária só do app. No Windows e no Linux a do sistema é dividida com todos: a limpeza de cache apagaria
/// arquivos de outros programas e, no Linux, os itens abertos do cofre ficariam à vista de outros usuários.
Future<Directory> appTempDir() async {
  if (Platform.isWindows) {
    return Directory('${(await getTemporaryDirectory()).path}\\NexaFiles').create(recursive: true);
  }
  if (!Platform.isLinux) return getTemporaryDirectory();
  final dir = await getApplicationCacheDirectory();
  final r = await Process.run('chmod', ['700', dir.path]);
  if (r.exitCode != 0) throw FileSystemException('${r.stderr}', dir.path);
  return dir;
}

Future<List<StorageVolume>> listVolumes() async {
  if (Platform.isAndroid) return _androidVolumes();
  if (Platform.isWindows) {
    // Num isolate: GetDiskFreeSpaceExW numa unidade de rede mapeada e desconectada espera o tempo limite do SMB
    // (dezenas de segundos), e na thread da interface isso congelava o app inteiro ao abrir.
    final raw = await Isolate.run(_windowsVolumes);
    return [
      for (final (root, total, free) in raw)
        StorageVolume(path: root, label: currentL10n.coreVolumeDisk(root), total: total, free: free),
    ];
  }
  if (Platform.isLinux) {
    final df = await Process.run('df', ['-B1', '--output=size,avail,target'], environment: {'LC_ALL': 'C'});
    return parseLinuxVolumes('${df.stdout}', await defaultHome());
  }
  return [StorageVolume(path: '/', label: currentL10n.coreVolumeSystem, total: 0, free: 0)];
}

/// Pasta do usuário (com o espaço do disco onde ela está) e discos montados. A raiz "/" fica de fora: analisar
/// /proc e /sys não faz sentido.
List<StorageVolume> parseLinuxVolumes(String df, String home) {
  final mounts = [
    for (final line in df.split('\n').skip(1))
      if (RegExp(r'^\s*(\d+)\s+(\d+)\s+(/.*)$').firstMatch(line) case final m?)
        (path: m[3]!, total: int.parse(m[1]!), free: int.parse(m[2]!)),
  ];
  final disk = mounts
      .where((m) => m.path == '/' || home == m.path || home.startsWith('${m.path}/'))
      .fold<({String path, int total, int free})?>(null, (a, b) => a == null || b.path.length > a.path.length ? b : a);
  return [
    StorageVolume(path: home, label: currentL10n.coreVolumeHome, total: disk?.total ?? 0, free: disk?.free ?? 0),
    for (final m in mounts)
      if (RegExp(r'^/(media|mnt|run/media)/').hasMatch(m.path) && m.total > 0)
        StorageVolume(path: m.path, label: m.path.split('/').last, total: m.total, free: m.free, removable: true),
  ];
}

Future<List<StorageVolume>> _androidVolumes() async {
  final out = <StorageVolume>[];
  final raw = await _channel.invokeListMethod<Map>('volumes') ?? const [];
  // Em paralelo: com cartão SD seriam idas e voltas ao lado nativo em fila na abertura.
  final stats = await Future.wait([for (final v in raw) _androidStat(v['path'] as String)]);
  for (final (i, v) in raw.indexed) {
    final path = v['path'] as String;
    final (total, free) = stats[i];
    out.add(
      StorageVolume(
        path: path,
        label: (v['primary'] == true) ? currentL10n.coreVolumeInternal : (v['label'] as String? ?? path),
        total: total,
        free: free,
        removable: v['removable'] == true,
      ),
    );
  }
  if (out.isNotEmpty) return out;
  // Android < 11: deriva as raízes a partir das pastas do app ("…/Android/data/<pacote>/files").
  final dirs = await getExternalStorageDirectories() ?? const <Directory>[];
  for (final (i, d) in dirs.indexed) {
    final idx = d.path.indexOf('/Android/');
    final root = idx > 0 ? d.path.substring(0, idx) : d.path;
    final (total, free) = await _androidStat(root);
    out.add(
      StorageVolume(
        path: root,
        label: i == 0 ? currentL10n.coreVolumeInternal : currentL10n.coreVolumeSdCard,
        total: total,
        free: free,
        removable: i > 0,
      ),
    );
  }
  return out;
}

Future<(int, int)> _androidStat(String path) async {
  try {
    final r = await _channel.invokeListMethod<int>('stat', {'path': path});
    if (r != null && r.length == 2) return (r[0], r[1]);
  } on PlatformException {
    // Volume ejetado ou sem permissão: mostra sem números em vez de quebrar a tela.
  }
  return (0, 0);
}

typedef _FreeSpaceNative = Int32 Function(Pointer<Utf16>, Pointer<Uint64>, Pointer<Uint64>, Pointer<Uint64>);
typedef _FreeSpaceDart = int Function(Pointer<Utf16>, Pointer<Uint64>, Pointer<Uint64>, Pointer<Uint64>);

/// (raiz "C:\\", total, livre para o usuário) de cada unidade com tamanho. Roda fora da thread da interface.
List<(String, int, int)> _windowsVolumes() {
  final k32 = DynamicLibrary.open('kernel32.dll');
  final drivesMask = k32.lookupFunction<Uint32 Function(), int Function()>('GetLogicalDrives')();
  final freeSpace = k32.lookupFunction<_FreeSpaceNative, _FreeSpaceDart>('GetDiskFreeSpaceExW');
  final out = <(String, int, int)>[];
  for (var i = 0; i < 26; i++) {
    if (drivesMask & (1 << i) == 0) continue;
    final root = '${String.fromCharCode(65 + i)}:\\';
    final name = root.toNativeUtf16();
    final avail = calloc<Uint64>(), total = calloc<Uint64>(), free = calloc<Uint64>();
    try {
      if (freeSpace(name, avail, total, free) != 0 && total.value > 0) {
        out.add((root, total.value, avail.value));
      }
    } finally {
      calloc.free(name);
      calloc.free(avail);
      calloc.free(total);
      calloc.free(free);
    }
  }
  return out;
}

/// Pasta inicial ao abrir o app: armazenamento interno no Android, pasta do usuário no Windows.
/// [volumes]: a lista já lida, para não consultar o Android de novo (cada volume é uma ida ao lado nativo).
Future<String> defaultHome({List<StorageVolume>? volumes}) async {
  if (Platform.isAndroid) {
    final vols = volumes ?? await listVolumes();
    return vols.isNotEmpty ? vols.first.path : '/storage/emulated/0';
  }
  return Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? Directory.current.path;
}

// ---- Player de vídeo (só Android; no resto vira no-op) ----

Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
  if (!Platform.isAndroid) return null;
  try {
    return await _channel.invokeMethod<T>(method, args);
  } on PlatformException {
    return null; // recurso de conforto: falhar não pode derrubar o player
  }
}

/// Brilho atual da tela (0..1).
Future<double> screenBrightness() async => await _call<double>('brightness') ?? .5;

/// Brilho só desta janela (0..1); -1 devolve ao brilho do sistema.
Future<void> setScreenBrightness(double v) => _call('setBrightness', {'value': v});

/// Volume de mídia: (atual, máximo).
Future<(int, int)> mediaVolume() async {
  final r = await _call<List<Object?>>('volume');
  return r == null ? (0, 15) : (r[0] as int, r[1] as int);
}

Future<void> setMediaVolume(int v) => _call('setVolume', {'value': v});

Future<void> keepScreenOn(bool on) => _call('keepScreenOn', {'on': on});

/// Sem prints nem miniatura nos apps recentes (Android).
Future<void> secureScreen(bool on) => _call('secureScreen', {'on': on});

/// Janela flutuante (picture-in-picture) com a proporção do vídeo.
Future<bool> enterPip(int w, int h) async => await _call<bool>('pip', {'w': w, 'h': h}) ?? false;

/// Liga/desliga a entrada automática em janela flutuante ao apertar Home.
Future<void> setAutoPip(bool on, {int w = 16, int h = 9}) => _call('autoPip', {'on': on, 'w': w, 'h': h});

/// true ao entrar na janela flutuante, false ao sair. Inicializado no primeiro uso (registra o canal).
final ValueNotifier<bool> pipMode = () {
  final n = ValueNotifier(false);
  if (Platform.isAndroid) {
    const MethodChannel('nexa/pip').setMethodCallHandler((call) async {
      if (call.method == 'pipChanged') n.value = call.arguments == true;
    });
  }
  return n;
}();

/// Soma 1 cada vez que o fone/caixa Bluetooth desconecta (Android: AUDIO_BECOMING_NOISY).
/// Os players escutam e pausam, se a opção estiver ligada. Inicializado no primeiro uso.
final ValueNotifier<int> audioNoisy = () {
  final n = ValueNotifier(0);
  if (Platform.isAndroid) {
    const MethodChannel('nexa/audio').setMethodCallHandler((call) async {
      if (call.method == 'noisy') n.value++;
    });
  }
  return n;
}();

// ---- Remetente ----

/// Liga/desliga a recepção de broadcasts do Wi-Fi (Android).
Future<void> setMulticastLock(bool on) => _call('multicastLock', {'on': on});

/// Carrega o motor da foto com IA já baixado. Lança se o Android recusar.
Future<void> loadPhotoEngine() => _channel.invokeMethod<void>('loadEngine');

/// Internet cobrada por uso (dados móveis, roteador do celular)? Fora do Android não há como saber: false.
Future<bool> isMeteredNetwork() async => Platform.isAndroid && (await _call<bool>('metered') ?? false);

/// Nome do aparelho para os outros verem no Remetente.
Future<String> deviceName() async {
  if (Platform.isAndroid) return await _call<String>('deviceName') ?? 'Android';
  return Platform.localHostname;
}

/// Troca as regras do Nexa no Firewall do Windows por uma que o libera só em redes privadas. O Windows pede a
/// permissão de administrador; false = negada ou falhou. Quem fechou o aviso do Windows fica com uma regra de
/// bloqueio, e o aviso não volta a aparecer.
Future<bool> allowInWindowsFirewall() async {
  // O caminho do programa entra como dado em base64, nunca como texto do script (que roda como administrador).
  final script =
      "\$exe = [Text.Encoding]::Unicode.GetString([Convert]::FromBase64String('${_utf16Base64(Platform.resolvedExecutable)}')); "
      r'Get-NetFirewallApplicationFilter -Program $exe -ErrorAction SilentlyContinue | Remove-NetFirewallRule; '
      r"New-NetFirewallRule -DisplayName 'Nexa Files' -Direction Inbound -Program $exe -Action Allow "
      r'-Profile Private -ErrorAction Stop | Out-Null';
  // Caminho completo, vindo do próprio Windows: um "powershell.exe" plantado em outra pasta não é chamado.
  final system = _systemDirectory();
  final shell = '$system\\WindowsPowerShell\\v1.0\\powershell.exe';
  try {
    final r = await Process.run(shell, [
      '-NoProfile',
      '-Command',
      "\$p = Start-Process -FilePath (Join-Path \$PSHOME 'powershell.exe') -Verb RunAs -WindowStyle Hidden -Wait "
          "-PassThru -ArgumentList '-NoProfile -EncodedCommand ${_utf16Base64(script)}'; exit \$p.ExitCode",
    ], workingDirectory: system);
    return r.exitCode == 0;
  } on ProcessException {
    return false;
  }
}

String _utf16Base64(String text) => base64Encode([
  for (final u in text.codeUnits) ...[u & 255, u >> 8],
]);

String _systemDirectory() {
  final get = DynamicLibrary.open(
    'kernel32.dll',
  ).lookupFunction<Uint32 Function(Pointer<Utf16>, Uint32), int Function(Pointer<Utf16>, int)>('GetSystemDirectoryW');
  final buffer = calloc<Uint16>(260).cast<Utf16>();
  try {
    return buffer.toDartString(length: get(buffer, 260));
  } finally {
    calloc.free(buffer);
  }
}

/// Traz a janela do Nexa para a frente no Windows; se o sistema não deixar, o ícone pisca na barra de tarefas.
void bringToFront() {
  if (!Platform.isWindows) return;
  final u32 = DynamicLibrary.open('user32.dll');
  final findWindow = u32
      .lookupFunction<
        IntPtr Function(IntPtr, IntPtr, Pointer<Utf16>, Pointer<Utf16>),
        int Function(int, int, Pointer<Utf16>, Pointer<Utf16>)
      >('FindWindowExW');
  final ownerOf = u32.lookupFunction<Uint32 Function(IntPtr, Pointer<Uint32>), int Function(int, Pointer<Uint32>)>(
    'GetWindowThreadProcessId',
  );
  final isMinimized = u32.lookupFunction<Int32 Function(IntPtr), int Function(int)>('IsIconic');
  final showWindow = u32.lookupFunction<Int32 Function(IntPtr, Int32), int Function(int, int)>('ShowWindow');
  final setForeground = u32.lookupFunction<Int32 Function(IntPtr), int Function(int)>('SetForegroundWindow');
  final className = 'FLUTTER_RUNNER_WIN32_WINDOW'.toNativeUtf16(); // win32_window.cpp
  final owner = calloc<Uint32>();
  try {
    var window = 0;
    while ((window = findWindow(0, window, className, nullptr)) != 0) {
      ownerOf(window, owner);
      if (owner.value != pid) continue; // outra janela do Nexa ou outro app em Flutter
      if (isMinimized(window) != 0) showWindow(window, 9); // SW_RESTORE
      setForeground(window);
      return;
    }
  } finally {
    calloc.free(owner);
    malloc.free(className);
  }
}
