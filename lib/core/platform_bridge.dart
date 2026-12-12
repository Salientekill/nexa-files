import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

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

Future<List<StorageVolume>> listVolumes() async {
  if (Platform.isAndroid) return _androidVolumes();
  if (Platform.isWindows) return _windowsVolumes();
  return [StorageVolume(path: '/', label: 'Sistema', total: 0, free: 0)];
}

Future<List<StorageVolume>> _androidVolumes() async {
  final out = <StorageVolume>[];
  final raw = await _channel.invokeListMethod<Map>('volumes') ?? const [];
  for (final v in raw) {
    final path = v['path'] as String;
    final (total, free) = await _androidStat(path);
    out.add(
      StorageVolume(
        path: path,
        label: (v['primary'] == true) ? 'Armazenamento interno' : (v['label'] as String? ?? path),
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
        label: i == 0 ? 'Armazenamento interno' : 'Cartão SD',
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

List<StorageVolume> _windowsVolumes() {
  final k32 = DynamicLibrary.open('kernel32.dll');
  final drivesMask = k32.lookupFunction<Uint32 Function(), int Function()>('GetLogicalDrives')();
  final freeSpace = k32.lookupFunction<_FreeSpaceNative, _FreeSpaceDart>('GetDiskFreeSpaceExW');
  final out = <StorageVolume>[];
  for (var i = 0; i < 26; i++) {
    if (drivesMask & (1 << i) == 0) continue;
    final root = '${String.fromCharCode(65 + i)}:\\';
    final name = root.toNativeUtf16();
    final avail = calloc<Uint64>(), total = calloc<Uint64>(), free = calloc<Uint64>();
    try {
      if (freeSpace(name, avail, total, free) != 0 && total.value > 0) {
        out.add(StorageVolume(path: root, label: 'Disco $root', total: total.value, free: avail.value));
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
Future<String> defaultHome() async {
  if (Platform.isAndroid) {
    final vols = await listVolumes();
    return vols.isNotEmpty ? vols.first.path : '/storage/emulated/0';
  }
  return Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? Directory.current.path;
}
