import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pro_video_editor/pro_video_editor.dart';

import '../../core/fs.dart';
import '../../core/gif_maker.dart';
import '../../core/jobs.dart';
import '../../core/platform_bridge.dart';
import '../browser/browser_controller.dart';
import '../viewers/video_controls.dart' show formatClock;
import '../widgets/common.dart';
import '../../l10n/l10n.dart';
import '../widgets/error_text.dart';

const _maxSeconds = 15; // GIF longo fica enorme; o ES também limita

/// "Vídeo para GIF" (como no ES): escolhe trecho, fluidez e tamanho e salva o .gif ao lado do vídeo.
Future<void> videoToGifFlow(BuildContext context, String path) async {
  final editor = ProVideoEditor.instance;
  final video = EditorVideo.file(File(path));
  VideoMetadata meta;
  try {
    meta = await editor.getMetadata(video);
  } on Object {
    if (context.mounted) showSnack(context, context.l10n.toolsVideoReadFailed);
    return;
  }
  if (!context.mounted) return;
  final opts = await showDialog<(Duration, int, int, int)>(
    context: context,
    builder: (_) => _GifDialog(duration: meta.duration),
  );
  if (opts == null || !context.mounted) return;
  final (start, seconds, fps, width) = opts;
  var w = meta.resolution.width, h = meta.resolution.height;
  if (meta.rotation % 180 != 0) (w, h) = (h, w);
  final height = (width * h / (w == 0 ? 1 : w)).round();
  final frames = seconds * fps;
  final nav = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Flexible(child: Text(ctx.l10n.toolsCreatingGif)),
          ],
        ),
      ),
    ),
  );
  try {
    final shots = await editor.getThumbnails(
      ThumbnailConfigs(
        video: video,
        outputSize: Size(width.toDouble(), height.toDouble()),
        boxFit: ThumbnailBoxFit.contain,
        timestamps: List.generate(frames, (i) => start + Duration(milliseconds: (i * 1000 / fps).round())),
        outputFormat: ThumbnailFormat.jpeg,
      ),
    );
    final gif = await Job.start((_) => framesToGif(shots, fps: fps)).result;
    final stem = baseName(path).replaceAll(RegExp(r'\.[^.]+$'), '');
    final out = await uniquePath(parentOf(path), '$stem.gif');
    await File(out).writeAsBytes(Uint8List.fromList(gif));
    await scanMedia([out]);
    BrowserController.instance.refresh();
    nav.pop();
    if (context.mounted) showSnack(context, context.l10n.toolsGifSaved(baseName(out)));
  } on Object catch (e) {
    nav.pop();
    if (context.mounted) showSnack(context, context.l10n.toolsGifFailed(describeError(e)));
  }
}

class _GifDialog extends StatefulWidget {
  const _GifDialog({required this.duration});
  final Duration duration;

  @override
  State<_GifDialog> createState() => _GifDialogState();
}

class _GifDialogState extends State<_GifDialog> {
  double _start = 0;
  int _seconds = 5, _fps = 12, _width = 480;

  @override
  Widget build(BuildContext context) {
    final total = widget.duration.inMilliseconds / 1000;
    final maxLen = total.clamp(1, _maxSeconds).floor();
    if (_seconds > maxLen) _seconds = maxLen;
    final maxStart = (total - _seconds).clamp(0, total).toDouble();
    if (_start > maxStart) _start = maxStart;
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.toolsGifTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.toolsGifStart(formatClock(Duration(milliseconds: (_start * 1000).round())))),
            Slider(
              value: _start,
              max: maxStart <= 0 ? 1 : maxStart,
              onChanged: maxStart <= 0 ? null : (v) => setState(() => _start = v),
            ),
            Text(l10n.toolsGifDuration(_seconds)),
            Slider(
              value: _seconds.toDouble(),
              min: 1,
              max: maxLen.toDouble() < 1 ? 1 : maxLen.toDouble(),
              divisions: maxLen > 1 ? maxLen - 1 : null,
              onChanged: maxLen <= 1 ? null : (v) => setState(() => _seconds = v.round()),
            ),
            const SizedBox(height: 8),
            Text(l10n.toolsGifSmoothness),
            const SizedBox(height: 4),
            SegmentedButton<int>(
              segments: [
                for (final fps in const [8, 12, 15]) ButtonSegment(value: fps, label: Text(l10n.toolsGifFps(fps))),
              ],
              selected: {_fps},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _fps = v.first),
            ),
            const SizedBox(height: 12),
            Text(l10n.toolsGifWidth),
            const SizedBox(height: 4),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 320, label: Text('320')),
                ButtonSegment(value: 480, label: Text('480')),
                ButtonSegment(value: 640, label: Text('640')),
              ],
              selected: {_width},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _width = v.first),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, (Duration(milliseconds: (_start * 1000).round()), _seconds, _fps, _width)),
          child: Text(l10n.toolsGifCreate),
        ),
      ],
    );
  }
}
