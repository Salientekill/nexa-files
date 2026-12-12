import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_video_editor/pro_video_editor.dart';
import 'package:video_player/video_player.dart' hide VideoAudioTrack;

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../core/platform_bridge.dart';
import '../browser/browser_controller.dart';
import '../widgets/common.dart';
import 'image_editor_page.dart' show editorPtBr;

const _thumbCount = 7;
const _speeds = [0.5, 0.75, 1.0, 1.5, 2.0];

/// Edita um vídeo (cortar trecho, silenciar, cortar/girar/espelhar, ajustes, filtros, desfoque,
/// texto/desenho/emojis por cima) e exporta "nome (editado).mp4" ao lado do original.
/// O editor só devolve os parâmetros; a exportação acontece depois que ele fecha.
Future<void> editVideoFlow(BuildContext context, String path) async {
  final result = await Navigator.of(context)
      .push<(CompleteParameters, bool)>(MaterialPageRoute(builder: (_) => VideoEditorPage(path: path)));
  if (result == null || !context.mounted) return;
  final (params, audioOn) = result;
  final speed = await _askSpeed(context);
  if (speed == null || !context.mounted) return;
  final name = baseName(path);
  final dot = name.lastIndexOf('.');
  final target = await uniquePath(parentOf(path), '${dot > 0 ? name.substring(0, dot) : name} (editado).mp4');
  final taskId = DateTime.now().microsecondsSinceEpoch.toString();
  final data = VideoRenderData(
    id: taskId,
    // O corte vai no próprio trecho: com velocidade no trecho, o corte global é ignorado.
    videoSegments: [
      VideoSegment(
        video: EditorVideo.file(File(path)),
        startTime: params.startTime,
        endTime: params.endTime,
        playbackSpeed: speed == 1 ? null : speed,
      ),
    ],
    outputFormat: VideoOutputFormat.mp4,
    enableAudio: audioOn,
    imageLayers: params.layers.isNotEmpty ? [ImageLayer(image: EditorLayerImage.memory(params.image))] : null,
    blur: params.blur,
    colorFilters: params.colorFilters.map((m) => ColorFilter(matrix: m)).toList(),
    transform: params.isTransformed
        ? ExportTransform(
            width: params.cropWidth,
            height: params.cropHeight,
            rotateTurns: params.rotateTurns,
            x: params.cropX,
            y: params.cropY,
            flipX: params.flipX,
            flipY: params.flipY,
          )
        : null,
  );
  if (!context.mounted) return;
  final ok = await _renderWithProgress(context, taskId, target, data);
  if (!context.mounted) return;
  if (ok) {
    await scanMedia([target]);
    BrowserController.instance.refresh();
    if (context.mounted) showSnack(context, 'Vídeo salvo em ${AppState.instance.friendlyPath(target)}');
  }
}

Future<double?> _askSpeed(BuildContext context) => showModalBottomSheet<double>(
  context: context,
  builder: (ctx) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Exportar vídeo', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text('Velocidade do vídeo final'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _speeds)
                ActionChip(
                  avatar: s == 1 ? const Icon(Icons.check_rounded, size: 18) : null,
                  label: Text(s == 1 ? 'Normal (1×)' : '$s×'),
                  onPressed: () => Navigator.pop(ctx, s),
                ),
            ],
          ),
        ],
      ),
    ),
  ),
);

/// Renderiza em [target] com barra de progresso e botão Cancelar. Apaga o arquivo se falhar.
Future<bool> _renderWithProgress(BuildContext context, String taskId, String target, VideoRenderData data) async {
  final editor = ProVideoEditor.instance;
  final nav = Navigator.of(context);
  var canceled = false;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Exportando vídeo…'),
        content: StreamBuilder<ProgressModel>(
          stream: editor.progressStreamById(taskId),
          builder: (ctx, snap) {
            final p = snap.data?.progress ?? 0;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: p > 0 ? p : null),
                const SizedBox(height: 10),
                Text('${(p * 100).round()}%'),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              canceled = true;
              editor.cancel(taskId);
            },
            child: const Text('Cancelar'),
          ),
        ],
      ),
    ),
  );
  try {
    await editor.renderVideoToFile(target, data);
    return !canceled;
  } on Object catch (e) {
    if (!canceled && context.mounted) showSnack(context, 'Não foi possível exportar: $e');
    return false;
  } finally {
    nav.pop();
    if (canceled && File(target).existsSync()) await File(target).delete().catchError((_) => File(target));
  }
}

class VideoEditorPage extends StatefulWidget {
  const VideoEditorPage({super.key, required this.path});
  final String path;

  @override
  State<VideoEditorPage> createState() => _VideoEditorPageState();
}

class _VideoEditorPageState extends State<VideoEditorPage> {
  final _editor = ProVideoEditor.instance;
  late final EditorVideo _video = EditorVideo.file(File(widget.path));
  late final VideoPlayerController _player = VideoPlayerController.file(File(widget.path));
  ProVideoController? _proCtrl;
  late VideoMetadata _meta;
  CompleteParameters? _result;
  String? _error;

  // Trecho escolhido no corte: o player volta ao início dele ao chegar no fim.
  TrimDurationSpan? _span, _pendingSeek;
  bool _seeking = false;

  late final _configs = ProImageEditorConfigs(
    i18n: editorPtBr,
    mainEditor: const MainEditorConfigs(
      tools: [
        SubEditorMode.paint,
        SubEditorMode.text,
        SubEditorMode.cropRotate,
        SubEditorMode.tune,
        SubEditorMode.filter,
        SubEditorMode.blur,
        SubEditorMode.emoji,
      ],
    ),
    // Desfocar/pixelar com o pincel não é suportado na exportação de vídeo.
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
    videoEditor: const VideoEditorConfigs(
      initialPlay: false,
      isAudioSupported: true,
      // As alças de corte ficam fora da faixa do gesto "voltar" do Android (~24–32 dp da borda).
      style: VideoEditorStyle(toolbarPadding: EdgeInsets.symmetric(horizontal: 40)),
    ),
    imageGeneration: const ImageGenerationConfigs(captureImageByteFormat: ImageByteFormat.rawStraightRgba),
  );

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      _meta = await _editor.getMetadata(_video);
      await _player.initialize();
      await _player.setLooping(false);
    } on Object {
      if (mounted) setState(() => _error = 'Não foi possível abrir este vídeo no editor.');
      return;
    }
    if (!mounted) return;
    _proCtrl = ProVideoController(
      videoPlayer: Center(
        child: AspectRatio(aspectRatio: _player.value.size.aspectRatio, child: VideoPlayer(_player)),
      ),
      initialResolution: _meta.resolution,
      videoDuration: _meta.duration,
      fileSize: _meta.fileSize,
    );
    _player.addListener(_onTick);
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadThumbnails());
  }

  Future<void> _loadThumbnails() async {
    if (!mounted) return;
    final width = MediaQuery.sizeOf(context).width / _thumbCount * MediaQuery.devicePixelRatioOf(context);
    final step = _meta.duration.inMilliseconds / _thumbCount;
    try {
      final bytes = await _editor.getThumbnails(
        ThumbnailConfigs(
          video: _video,
          outputSize: Size.square(width),
          boxFit: ThumbnailBoxFit.cover,
          timestamps: List.generate(_thumbCount, (i) => Duration(milliseconds: ((i + .5) * step).round())),
          outputFormat: ThumbnailFormat.jpeg,
        ),
      );
      if (mounted) _proCtrl?.thumbnails = bytes.map(MemoryImage.new).toList();
    } on Object {
      // Miniaturas da barra de corte são só visuais: sem elas o editor funciona igual.
    }
  }

  void _onTick() {
    final pos = _player.value.position;
    _proCtrl?.setPlayTime(pos);
    final end = _span?.end ?? _meta.duration;
    if (pos >= end) _seekTo(_span ?? TrimDurationSpan(start: Duration.zero, end: _meta.duration));
  }

  Future<void> _seekTo(TrimDurationSpan span) async {
    _span = span;
    if (_seeking) {
      _pendingSeek = span; // atende só o pedido mais recente
      return;
    }
    _seeking = true;
    _proCtrl?.pause();
    _proCtrl?.setPlayTime(span.start);
    await _player.pause();
    await _player.seekTo(span.start);
    _seeking = false;
    final next = _pendingSeek;
    _pendingSeek = null;
    if (next != null) await _seekTo(next);
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(icon: Icons.videocam_off_rounded, title: _error!),
      );
    }
    final ctrl = _proCtrl;
    if (ctrl == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return ProImageEditor.video(
      ctrl,
      configs: _configs,
      callbacks: ProImageEditorCallbacks(
        // O editor chama "concluir" e depois "fechar": guarda e fecha uma vez, devolvendo os parâmetros.
        onCompleteWithParameters: (p) async => _result = p,
        onCloseEditor: (mode) {
          final r = _result;
          Navigator.pop(context, mode == EditorMode.main && r != null ? (r, ctrl.isAudioEnabled) : null);
        },
        videoEditorCallbacks: VideoEditorCallbacks(
          onPause: _player.pause,
          onPlay: _player.play,
          onMuteToggle: (muted) => _player.setVolume(muted ? 0 : 1),
          onTrimSpanUpdate: (_) {
            if (_player.value.isPlaying) ctrl.pause();
          },
          onTrimSpanEnd: _seekTo,
        ),
      ),
    );
  }
}
