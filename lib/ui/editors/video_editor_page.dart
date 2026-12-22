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
import '../../core/file_kinds.dart';
import '../widgets/common.dart';
import '../widgets/file_picker_page.dart';
import 'image_editor_page.dart' show editorI18n;
import '../../l10n/l10n.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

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
  final trimmed = (params.startTime ?? Duration.zero) > Duration.zero || params.endTime != null;
  final options = await _askExport(context, trimmed: trimmed);
  if (options == null || !context.mounted) return;
  final (speed, music, keepOriginal, removeMiddle) = options;
  final total = removeMiddle
      ? (await ProVideoEditor.instance.getMetadata(EditorVideo.file(File(path)))).duration
      : null;
  if (!context.mounted) return;
  final spans = removeMiddle
      ? outsideSpans(params.startTime, params.endTime, total: total)
      : [(params.startTime, params.endTime)];
  if (spans.isEmpty) return showSnack(context, context.l10n.editorWholeVideoMarked);
  final name = baseName(path);
  final dot = name.lastIndexOf('.');
  final target = await uniquePath(
    parentOf(path),
    '${currentL10n.editorEditedFileName(dot > 0 ? name.substring(0, dot) : name)}.mp4',
  );
  final taskId = DateTime.now().microsecondsSinceEpoch.toString();
  final data = VideoRenderData(
    id: taskId,
    // O corte vai no próprio trecho: com velocidade no trecho, o corte global é ignorado.
    videoSegments: [
      for (final (start, end) in spans)
        VideoSegment(
          video: EditorVideo.file(File(path)),
          startTime: start,
          endTime: end,
          playbackSpeed: speed == 1 ? null : speed,
          // Com música: som original mais baixo (ou mudo) para a música aparecer.
          volume: music == null ? null : (keepOriginal ? .35 : 0),
        ),
    ],
    audioTracks: music == null
        ? const []
        : [VideoAudioTrack(path: music, loop: true, fadeOutDuration: const Duration(seconds: 2))],
    outputFormat: VideoOutputFormat.mp4,
    enableAudio: audioOn || music != null,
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
    if (context.mounted) showSnack(context, context.l10n.editorVideoSavedTo(AppState.instance.friendlyPath(target)));
  }
}

/// Trechos que sobram ao remover o meio [start]..[end] (null = começo/fim do vídeo): o início até
/// [start] e de [end] até o fim, sem trechos vazios.
/// [total]: duração do vídeo; um [end] a menos de 100 ms do fim conta como o fim.
List<(Duration?, Duration?)> outsideSpans(Duration? start, Duration? end, {Duration? total}) => [
  if (start != null && start > Duration.zero) (null, start),
  if (end != null && (total == null || end < total - const Duration(milliseconds: 100))) (end, null),
];

/// Opções de exportação: velocidade, música de fundo (opcional), se mantém o som original e, com um
/// trecho marcado ([trimmed]), se exporta só ele ou o vídeo sem ele.
Future<(double, String?, bool, bool)?> _askExport(BuildContext context, {required bool trimmed}) {
  var speed = 1.0;
  String? music;
  var keepOriginal = true;
  var removeMiddle = false;
  return showModalBottomSheet<(double, String?, bool, bool)>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final l10n = ctx.l10n;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.editorExportVideo, style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                if (trimmed) ...[
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: false, label: Text(l10n.editorKeepSegment)),
                      ButtonSegment(value: true, label: Text(l10n.editorRemoveSegment)),
                    ],
                    selected: {removeMiddle},
                    onSelectionChanged: (v) => setState(() => removeMiddle = v.first),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    removeMiddle ? l10n.editorRemoveSegmentHint : l10n.editorKeepSegmentHint,
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                ],
                Text(l10n.editorSpeed),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in _speeds)
                      ChoiceChip(
                        label: Text(s == 1 ? l10n.editorSpeedNormal : '$s×'),
                        selected: speed == s,
                        onSelected: (_) => setState(() => speed = s),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const LineIcon(Icons.library_music_rounded),
                  title: Text(music == null ? l10n.editorBackgroundMusic : baseName(music!)),
                  subtitle: Text(music == null ? l10n.editorNoMusicHint : l10n.editorTapToChange),
                  trailing: music == null
                      ? null
                      : IconButton(
                          tooltip: l10n.editorRemoveMusic,
                          icon: const LineIcon(Icons.close_rounded),
                          onPressed: () => setState(() => music = null),
                        ),
                  onTap: () async {
                    final picked = await pickFiles(ctx, FileKind.audio, title: l10n.editorBackgroundMusic);
                    if (picked != null && picked.isNotEmpty) setState(() => music = picked.first);
                  },
                ),
                if (music != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.editorKeepOriginalAudio),
                    subtitle: Text(l10n.editorKeepOriginalAudioHint),
                    value: keepOriginal,
                    onChanged: (v) => setState(() => keepOriginal = v),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(ctx, (speed, music, keepOriginal, removeMiddle)),
                    icon: const LineIcon(Icons.movie_creation_rounded),
                    label: Text(l10n.editorExport),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Junta vários vídeos (na ordem dada) num só, salvo na pasta [dir].
Future<void> mergeVideosFlow(BuildContext context, List<String> paths, String dir) async {
  final l10n = context.l10n;
  final name = await promptText(
    context,
    l10n.editorMergeVideosTitle(paths.length),
    initial: l10n.editorMergedVideosName,
    label: l10n.name,
    ok: l10n.editorMerge,
    validate: validateName,
  );
  if (name == null || !context.mounted) return;
  final target = await uniquePath(dir, name.toLowerCase().endsWith('.mp4') ? name : '$name.mp4');
  final taskId = DateTime.now().microsecondsSinceEpoch.toString();
  final data = VideoRenderData(
    id: taskId,
    videoSegments: [for (final p in paths) VideoSegment(video: EditorVideo.file(File(p)))],
    outputFormat: VideoOutputFormat.mp4,
  );
  if (!context.mounted) return;
  if (await _renderWithProgress(context, taskId, target, data) && context.mounted) {
    await scanMedia([target]);
    BrowserController.instance.refresh();
    if (context.mounted) showSnack(context, l10n.editorVideoSavedTo(AppState.instance.friendlyPath(target)));
  }
}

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
        title: Text(context.l10n.editorExportingVideo),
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
            child: Text(context.l10n.cancel),
          ),
        ],
      ),
    ),
  );
  try {
    await editor.renderVideoToFile(target, data);
    return !canceled;
  } on Object catch (e) {
    if (!canceled && context.mounted) showSnack(context, context.l10n.editorExportFailed(describeError(e)));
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
    i18n: editorI18n,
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
      if (mounted) setState(() => _error = context.l10n.editorVideoOpenFailed);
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
