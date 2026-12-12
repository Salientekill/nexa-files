import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/file_kinds.dart';
import '../../core/resume_store.dart';
import '../../core/thumbs.dart';
import 'folder_icon.dart';
import '../../core/format.dart';
import '../../core/fs.dart';

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Barra de uso com cor de status (verde / âmbar a partir de 75% / vermelho a partir de 90%).
class UsageBar extends StatelessWidget {
  const UsageBar(this.fraction, {super.key, this.height = 10});
  final double fraction;
  final double height;

  static Color statusColor(double f) => f >= .9
      ? const Color(0xFFE5484D)
      : f >= .75
      ? const Color(0xFFF5A524)
      : const Color(0xFF17A34A);

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: LinearProgressIndicator(
      value: fraction.clamp(0, 1),
      minHeight: height,
      color: statusColor(fraction),
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: scheme.outline),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// Ícone do arquivo: miniatura real para imagens, ícone colorido por categoria para o resto.
class FileIcon extends StatelessWidget {
  const FileIcon({super.key, required this.path, required this.isDir, this.size = 44});
  final String path;
  final bool isDir;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (isDir) return FolderIcon(path: path, size: size);
    final b = Theme.of(context).brightness;
    final kind = FileKind.of(path);
    final color = isDir ? (b == Brightness.dark ? folderColorDark : folderColorLight) : kind.color(b);
    final radius = BorderRadius.circular(size * .3 > 14 ? 14 : size * .3); // miniaturas grandes: cantos de galeria
    if (!isDir && kind == FileKind.image && extensionOf(path) != 'svg' && extensionOf(path) != 'psd') {
      final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
      return ClipRRect(
        borderRadius: radius,
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: px, // decodifica no tamanho da miniatura: rolagem leve mesmo com fotos de 50 MP
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _tile(color, kind.icon, radius),
        ),
      );
    }
    final tile = _tile(color, isDir ? Icons.folder_rounded : kind.icon, radius);
    if (isDir || !hasMediaThumb(path)) return tile;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return FutureBuilder<Uint8List?>(
      future: mediaThumb(path, px),
      builder: (context, snap) {
        final bytes = snap.data;
        if (bytes == null) return tile;
        final img = ClipRRect(
          borderRadius: radius,
          child: Image.memory(bytes, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true),
        );
        if (kind != FileKind.video) return img;
        final watched = ResumeStore.progress(path);
        return Stack(
          alignment: Alignment.center,
          children: [
            img,
            Icon(Icons.play_circle_fill_rounded, color: Colors.white.withValues(alpha: .9), size: size * .4),
            if (watched != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ClipRRect(
                  borderRadius: BorderRadius.vertical(bottom: radius.bottomLeft),
                  child: LinearProgressIndicator(
                    value: watched,
                    minHeight: 3,
                    color: Colors.orangeAccent,
                    backgroundColor: Colors.black45,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _tile(Color color, IconData icon, BorderRadius radius) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: radius),
    child: Icon(icon, color: color, size: size * .55),
  );
}

/// "1 arquivo" / "3 arquivos": evita o "arquivo(s)" robótico na interface.
String plural(int n, String one, String many) => '${formatCount(n)} ${n == 1 ? one : many}';

String entrySubtitle(FsEntry e) =>
    e.isDir ? formatRelativeDate(e.modified) : '${formatBytes(e.size)} • ${formatRelativeDate(e.modified)}';

void showSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String ok = 'Confirmar',
  String cancel = 'Cancelar',
  bool destructive = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancel)),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<String?> promptText(
  BuildContext context,
  String title, {
  String initial = '',
  String label = 'Nome',
  String? Function(String)? validate,
  String ok = 'OK',
  bool obscure = false,
}) {
  final ctrl = TextEditingController(text: initial);
  final dot = initial.lastIndexOf('.');
  ctrl.selection = TextSelection(baseOffset: 0, extentOffset: dot > 0 ? dot : initial.length);
  String? error;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void submit() {
          final err = validate?.call(ctrl.text);
          if (err != null) {
            setState(() => error = err);
          } else {
            Navigator.pop(ctx, ctrl.text.trim());
          }
        }

        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            obscureText: obscure,
            decoration: InputDecoration(labelText: label, errorText: error),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: submit, child: Text(ok)),
          ],
        );
      },
    ),
  );
}
