import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/apps.dart';
import '../../core/fs.dart';
import '../../core/trash.dart';

// Pastas amarelas com emblema (câmera no DCIM, nota em Music…) e ícone do app nas pastas criadas
// por apps (WhatsApp, Telegram, Android/data/<pacote>), como no ES File Explorer.

const _folder = Color(0xFFFFB300);
const _folderTab = Color(0xFFF59300);

const _emblems = <String, IconData>{
  'dcim': Icons.photo_camera_rounded,
  'camera': Icons.photo_camera_rounded,
  'download': Icons.download_rounded,
  'downloads': Icons.download_rounded,
  'android': Icons.android_rounded,
  'movies': Icons.play_arrow_rounded,
  'videos': Icons.play_arrow_rounded,
  'video': Icons.play_arrow_rounded,
  'music': Icons.music_note_rounded,
  'audio': Icons.music_note_rounded,
  'pictures': Icons.image_rounded,
  'images': Icons.image_rounded,
  'screenshots': Icons.screenshot_rounded,
  'ringtones': Icons.ring_volume_rounded,
  'notifications': Icons.notifications_rounded,
  'alarms': Icons.alarm_rounded,
  'documents': Icons.description_rounded,
  'podcasts': Icons.podcasts_rounded,
  'audiobooks': Icons.headphones_rounded,
  'recordings': Icons.mic_rounded,
  'backups': Icons.backup_rounded,
  'bluetooth': Icons.bluetooth_rounded,
  vaultFolderName: Icons.lock_rounded,
  trashFolderName: Icons.delete_rounded,
};

/// Emblema da pasta [path], ou null.
IconData? folderEmblem(String path) {
  final name = baseName(path);
  final parent = parentOf(path);
  if (Platform.isAndroid && parent.endsWith('/storage/emulated') && int.tryParse(name) != null) {
    return switch (name) {
      '0' => Icons.home_rounded, // armazenamento principal
      '999' => Icons.filter_none_rounded, // apps duplicados (Xiaomi)
      _ => Icons.person_rounded, // segundo espaço / pasta segura / perfil de trabalho
    };
  }
  if (parent == '/storage' && name != 'emulated' && name != 'self') return Icons.sd_card_rounded;
  return _emblems[name.toLowerCase()] ?? _emblems[name];
}

/// Pacote do app dono da pasta: `Android/{data,obb,media}/<pacote>` ou nome igual ao de um app instalado.
Future<String?> folderApp(String path) async {
  if (!Platform.isAndroid) return null;
  final name = baseName(path);
  final parentName = baseName(parentOf(path)).toLowerCase();
  if ({'data', 'obb', 'media'}.contains(parentName) && baseName(parentOf(parentOf(path))) == 'Android') {
    return name.contains('.') ? name : null;
  }
  if (_emblems.containsKey(name.toLowerCase())) return null;
  return (await _appsByLabel)[name.toLowerCase()];
}

// Carregado uma vez: nome do app em minúsculas -> pacote.
final Future<Map<String, String>> _appsByLabel = () async {
  try {
    return {for (final a in await listApps()) a.label.toLowerCase(): a.package};
  } on Object {
    return <String, String>{};
  }
}();

final _iconOf = <String, Future<Uint8List?>>{};

class FolderIcon extends StatelessWidget {
  const FolderIcon({super.key, this.path, this.emblem, this.size = 44});
  final String? path;
  final IconData? emblem;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = path;
    final mark = emblem ?? (p == null ? null : folderEmblem(p));
    final base = _shape(mark);
    if (p == null || mark != null || !Platform.isAndroid || !AppState.instance.settings.folderAppIcons) return base;
    return FutureBuilder<Uint8List?>(
      future: _iconOf[p] ??= folderApp(p).then((pkg) => pkg == null ? null : appIcon(pkg)),
      builder: (_, snap) {
        final bytes = snap.data;
        if (bytes == null) return base;
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            children: [
              base,
              Positioned(
                left: size * .3,
                top: size * .36,
                width: size * .42,
                height: size * .42,
                child: Image.memory(bytes, gaplessPlayback: true),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _shape(IconData? mark) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Icon(Icons.folder_rounded, size: size, color: _folder),
        // aba mais escura, como uma pasta de papel
        Positioned(
          left: size * .1,
          top: size * .16,
          child: Container(
            width: size * .36,
            height: size * .07,
            decoration: BoxDecoration(color: _folderTab, borderRadius: BorderRadius.circular(size * .03)),
          ),
        ),
        if (mark != null)
          Positioned(
            top: size * .38,
            child: Icon(mark, size: size * .38, color: Colors.white),
          ),
      ],
    ),
  );
}
