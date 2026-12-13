import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

import '../image_editor_page.dart' show editorI18n;

/// Texto, desenho e figuras por cima do quadro [frame]; devolve só a camada, em PNG transparente.
class OverlayEditorPage extends StatefulWidget {
  const OverlayEditorPage({super.key, required this.frame, required this.canvas});
  final Widget frame;
  final Size canvas;

  @override
  State<OverlayEditorPage> createState() => _OverlayEditorPageState();
}

class _OverlayEditorPageState extends State<OverlayEditorPage> {
  late final _controller = ProVideoController(
    videoPlayer: Center(
      child: AspectRatio(aspectRatio: widget.canvas.aspectRatio, child: widget.frame),
    ),
    initialResolution: widget.canvas,
    videoDuration: const Duration(seconds: 1),
    fileSize: 0,
  );
  CompleteParameters? _result;

  @override
  Widget build(BuildContext context) => ProImageEditor.video(
    _controller,
    configs: ProImageEditorConfigs(
      i18n: editorI18n,
      mainEditor: const MainEditorConfigs(tools: [SubEditorMode.text, SubEditorMode.emoji, SubEditorMode.paint]),
      paintEditor: const PaintEditorConfigs(
        tools: [
          PaintMode.freeStyle,
          PaintMode.arrow,
          PaintMode.line,
          PaintMode.rect,
          PaintMode.circle,
          PaintMode.dashLine,
          PaintMode.polygon,
          PaintMode.eraser,
        ],
      ),
      videoEditor: const VideoEditorConfigs(showControls: false, enableTrimBar: false),
      imageGeneration: const ImageGenerationConfigs(outputFormat: OutputFormat.png),
    ),
    callbacks: ProImageEditorCallbacks(
      onCompleteWithParameters: (p) async => _result = p,
      onCloseEditor: (mode) {
        final r = _result;
        Navigator.pop(context, mode == EditorMode.main && r != null && r.layers.isNotEmpty ? r.image : null);
      },
    ),
  );
}
