import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/platform_bridge.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/resume_store.dart';
import '../../core/thumbs.dart';
import 'folder_icon.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';

/// Ícone em quadrado arredondado colorido, a assinatura visual da tela inicial; usado em listas,
/// cards e menus do app inteiro para cada recurso ter sempre a mesma cor.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, this.color, {super.key, this.size = 40});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .3),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(color, Colors.white, .18)!, color],
      ),
    ),
    child: Icon(icon, color: Colors.white, size: size * .54),
  );
}

/// Anel de uso com a porcentagem no meio (mesma linguagem do card de armazenamento da tela inicial).
class UsageRing extends StatelessWidget {
  const UsageRing(this.fraction, {super.key, this.size = 42, this.stroke = 4.5});
  final double fraction;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: fraction),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, f, _) => CircularProgressIndicator(
            value: f,
            strokeWidth: stroke,
            strokeCap: StrokeCap.round,
            color: UsageBar.statusColor(fraction),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        ),
        Center(
          child: Text(
            '${(fraction * 100).round()}%',
            style: TextStyle(fontSize: size * .26, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}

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
            TweenAnimationBuilder<double>(
              tween: Tween(begin: .85, end: 1),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 450),
              curve: Curves.easeOutBack,
              builder: (_, k, child) => Transform.scale(scale: k, child: child),
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(color: scheme.surfaceContainerHigh, shape: BoxShape.circle),
                child: Icon(icon, size: 48, color: scheme.primary),
              ),
            ),
            const SizedBox(height: 20),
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

/// Cores que as pessoas já ligam a cada tipo de documento.
const _extColors = {
  'pdf': Color(0xFFD93A3A),
  'doc': _word, 'docx': _word, 'odt': _word, 'rtf': _word, //
  'xls': _sheet, 'xlsx': _sheet, 'ods': _sheet, 'csv': _sheet,
  'ppt': _slides, 'pptx': _slides, 'odp': _slides,
  'epub': Color(0xFF7E57C2),
};
const _word = Color(0xFF2F6FDE), _sheet = Color(0xFF1E8E4E), _slides = Color(0xFFC74E17);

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
    final pdf = extensionOf(path) == 'pdf';
    final color = _extColors[extensionOf(path)] ?? kind.color(b);
    final icon = pdf ? Icons.picture_as_pdf_rounded : kind.icon;
    final radius = BorderRadius.circular(size * .3 > 14 ? 14 : size * .3); // miniaturas grandes: cantos de galeria
    final thumbs = AppState.instance.settings.thumbnails;
    if (thumbs && !isDir && kind == FileKind.image && extensionOf(path) != 'svg' && extensionOf(path) != 'psd') {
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
          errorBuilder: (_, _, _) => _tile(color, icon, radius),
        ),
      );
    }
    final tile = _tile(color, icon, radius);
    if (isDir || !thumbs || !hasMediaThumb(path)) return tile;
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
    decoration: BoxDecoration(color: color, borderRadius: radius),
    child: _label == null
        ? Icon(icon, color: Colors.white, size: size * .58)
        : ExcludeSemantics(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: size * .42),
                Text(
                  _label!,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(color: Colors.white, fontSize: size * .22, fontWeight: FontWeight.w800, height: 1.1),
                ),
              ],
            ),
          ),
  );

  /// "XLSX" no ícone, quando o desenho sozinho não diz o tipo. null: ícone pequeno ou extensão longa.
  String? get _label {
    final ext = extensionOf(path);
    if (size < 40 || !RegExp(r'^[a-z0-9]{1,4}$').hasMatch(ext)) return null;
    return const {FileKind.video, FileKind.audio, FileKind.apk}.contains(FileKind.of(path)) ? null : ext.toUpperCase();
  }
}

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
  String? ok,
  String? cancel,
  bool destructive = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancel ?? context.l10n.cancel)),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok ?? context.l10n.commonConfirm),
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
  String? label,
  String? Function(String)? validate,
  String? ok,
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
            decoration: InputDecoration(labelText: label ?? context.l10n.name, errorText: error),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.cancel)),
            FilledButton(onPressed: submit, child: Text(ok ?? context.l10n.ok)),
          ],
        );
      },
    ),
  );
}

IconData volumeIcon(StorageVolume v) => v.removable
    ? Icons.sd_card_rounded
    : Platform.isAndroid
    ? Icons.smartphone_rounded
    : Icons.storage_rounded;
