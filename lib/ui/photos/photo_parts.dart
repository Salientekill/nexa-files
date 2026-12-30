import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../core/media_tools.dart' show dropWorkDir, mediaWorkDir;
import '../../core/photo_out.dart';
import '../../l10n/l10n.dart';
import '../media/media_parts.dart' show mediaStem;
import '../pdf/pdf_save_sheet.dart' show announceChange, savePlaceFor;
import '../viewers/image_viewer.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/photo_thumb.dart';

/// O que as telas de foto têm em comum: um trabalho por vez, o erro em palavras e o arquivo temporário para enviar.
mixin PhotoWork<W extends StatefulWidget> on State<W> {
  bool busy = false;
  double? workProgress; // do download de um modelo
  String? workLabel;
  bool stopped = false;
  Future<Directory>? _work;
  bool _shared = false; // quem recebeu ainda pode estar lendo: a pasta fica até o próximo uso

  Future<Directory> get work => _work ??= mediaWorkDir();

  /// Roda [job] mostrando que está ocupado. Devolve null se deu errado (e aí já avisou).
  Future<T?> doing<T>(Future<T> Function() job, {String? label}) async {
    if (busy) return null;
    setState(() {
      busy = true;
      stopped = false;
      workLabel = label;
      workProgress = null;
    });
    try {
      final out = await job();
      return mounted ? out : null;
    } on Object catch (e) {
      debugPrint('foto: $e');
      if (mounted && !stopped) {
        showSnack(context, context.l10n.photoFailed(e is FileSystemException ? describeError(e) : ''));
      }
      return null;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Compartilha [bytes] com o nome [name].
  Future<void> sharePhoto(Uint8List bytes, String name) async {
    final path = await writePhoto((await work).path, name, bytes);
    _shared = true;
    await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
  }

  Future<void> shareFiles(List<String> paths) async {
    _shared = true;
    await SharePlus.instance.share(ShareParams(files: [for (final p in paths) XFile(p)]));
  }

  /// Salva [bytes] ao lado de [source], avisa e fecha a tela.
  Future<void> savePhoto(Uint8List bytes, String source, String name, {bool close = true}) async {
    final path = await writePhoto(savePlaceFor(source), name, bytes);
    announceChange(path);
    if (mounted) photoSaved(context, path, close: close);
  }

  @override
  void dispose() {
    stopped = true;
    if (_work case final w? when !_shared) unawaited(dropWorkDir(w));
    super.dispose();
  }
}

/// "Salva em …", com um atalho para ver a foto.
void photoSaved(BuildContext context, String path, {bool close = true}) {
  final l = context.l10n, nav = Navigator.of(context);
  showSnack(
    context,
    l.photoSavedTo(AppState.instance.friendlyPath(parentOf(path))),
    action: (
      l.photoSee,
      () => nav.push(
        MaterialPageRoute<void>(
          builder: (_) => ImageViewer(paths: [path], initial: path),
        ),
      ),
    ),
  );
  if (close) nav.pop();
}

/// O nome do arquivo novo: o original com algo no fim.
String photoName(String source, String Function(String stem) name) => '${name(mediaStem(baseName(source)))}.jpg';

/// Um título e o que ele controla.
class PhotoSection extends StatelessWidget {
  const PhotoSection(this.title, {super.key, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          ?trailing,
        ],
      ),
      child,
    ],
  );
}

/// Escolha única em botões colados, da largura da tela.
class PhotoSegments<T extends Object> extends StatelessWidget {
  const PhotoSegments({super.key, required this.values, required this.value, required this.onChanged});
  final Map<T, String> values;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => SegmentedButton<T>(
    showSelectedIcon: false,
    segments: [
      for (final MapEntry(:key, value: label) in values.entries)
        ButtonSegment(
          value: key,
          label: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
        ),
    ],
    selected: {value},
    onSelectionChanged: onChanged == null ? null : (v) => onChanged!(v.first),
  );
}

/// Os controles embaixo da foto. Com letra grande ou tela baixa eles rolam, e a foto continua à vista.
class PhotoControls extends StatelessWidget {
  const PhotoControls({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: 620, maxHeight: MediaQuery.sizeOf(context).height * .42),
    child: SingleChildScrollView(child: child),
  );
}

/// Bolinha de cor; a escolhida ganha um anel.
class ColorDot extends StatelessWidget {
  const ColorDot({super.key, required this.color, required this.label, required this.selected, required this.onTap});
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 28,
          child: Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: selected ? scheme.primary : Colors.transparent, width: 2),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: Border.all(color: scheme.outlineVariant),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Véu com o andamento, por cima da foto.
class PhotoBusy extends StatelessWidget {
  const PhotoBusy({super.key, required this.label, this.progress, this.onStop});
  final String label;
  final double? progress;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black54,
    child: Center(
      child: Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            CircularProgressIndicator(value: progress),
            Text(label, style: const TextStyle(color: Colors.white)),
            if (onStop != null) TextButton(onPressed: onStop, child: Text(context.l10n.cancel)),
          ],
        ),
      ),
    ),
  );
}

ImageProvider thumbImage(BuildContext context, String path, double side) =>
    photoThumb(path, (side * MediaQuery.devicePixelRatioOf(context)).round());

/// Miniatura que preenche o espaço dado, com cantos arredondados.
class PhotoTile extends StatelessWidget {
  const PhotoTile({super.key, required this.path, required this.onTap, this.onLongPress, this.radius = 14});
  final String path;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double radius;

  @override
  Widget build(BuildContext context) => Semantics(
    label: baseName(path),
    image: true,
    button: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: LayoutBuilder(
          builder: (context, box) => Ink.image(
            image: thumbImage(context, path, box.biggest.longestSide),
            fit: BoxFit.cover,
            onImageError: (_, _) {},
            child: InkWell(onTap: onTap, onLongPress: onLongPress),
          ),
        ),
      ),
    ),
  );
}
