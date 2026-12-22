import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pro_video_editor/pro_video_editor.dart';
import 'package:video_player/video_player.dart' hide VideoAudioTrack;

import '../../../core/app_state.dart';
import '../../../core/file_kinds.dart';
import '../../../core/fs.dart';
import '../../../core/platform_bridge.dart';
import '../../../core/timeline.dart';
import '../../../l10n/l10n.dart';
import '../../browser/browser_controller.dart';
import '../../viewers/video_controls.dart' show formatClock;
import '../../widgets/common.dart';
import '../../widgets/file_picker_page.dart';
import 'overlay_editor_page.dart';
import 'green_screen.dart';
import 'timeline_player.dart';
import 'timeline_render.dart';
import 'timeline_sheets.dart';
import 'timeline_strip.dart';
import '../../widgets/line_icon.dart';

const _thumbCount = 12;
const _undoLimit = 50;

/// Editor de vídeo com linha do tempo: vários vídeos e fotos, transições, textos e músicas.
class TimelinePage extends StatefulWidget {
  const TimelinePage({super.key, required this.paths});
  final List<String> paths;

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> with SingleTickerProviderStateMixin {
  final _editor = ProVideoEditor.instance;
  late final _player = TimelinePlayer(this)..addListener(_onPlayer);
  final _position = ValueNotifier(Duration.zero);
  final _thumbs = <String, List<ImageProvider>>{};
  List<Timeline> _undo = const [], _redo = const [];
  Timeline _timeline = const Timeline();
  Timeline? _saved; // último exportado: sair sem mudar nada não pergunta
  Timeline? _beforeDrag;
  int? _selected;
  int _nextId = 0;
  double _scale = 40;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _add(widget.paths, first: true));
  }

  @override
  void dispose() {
    _player.dispose();
    _position.dispose();
    super.dispose();
  }

  void _onPlayer() {
    _position.value = _player.position;
    if (mounted) setState(() {});
  }

  // ---- edição

  void _edit(Timeline next, {int? Function()? select}) {
    setState(() {
      _undo = [..._undo.skip(max(0, _undo.length - _undoLimit)), _timeline];
      _redo = const [];
      _timeline = next;
      if (select != null) _selected = select();
    });
    _player.timeline = next;
  }

  void _restore({required bool undo}) {
    final from = undo ? _undo : _redo;
    if (from.isEmpty) return;
    _player.pause();
    final rest = from.sublist(0, from.length - 1);
    setState(() {
      if (undo) {
        _redo = [..._redo, _timeline];
        _undo = rest;
      } else {
        _undo = [..._undo, _timeline];
        _redo = rest;
      }
      _timeline = from.last;
      _selected = null;
    });
    _player.timeline = _timeline;
  }

  void _dragging(Timeline t) {
    _player.pause();
    _beforeDrag ??= _timeline;
    setState(() => _timeline = t);
  }

  void _dragged() {
    final before = _beforeDrag, now = _timeline;
    _beforeDrag = null;
    if (before == null || identical(before, now)) return;
    _timeline = before; // um arraste inteiro é um passo só no desfazer
    _edit(now);
  }

  Future<void> _add(List<String> paths, {bool first = false}) async {
    setState(() => _loading = true);
    final clips = <TimelineClip>[];
    final failed = <String>[];
    for (final path in paths) {
      try {
        clips.add(await _read(path));
      } on Object {
        failed.add(baseName(path));
      }
    }
    if (!mounted) return;
    setState(() => _loading = false);
    if (failed.isNotEmpty) showSnack(context, context.l10n.timelineOpenFailed(failed.join(', ')));
    if (clips.isEmpty) {
      if (first) Navigator.pop(context);
      return;
    }
    final next = _timeline.copyWith(clips: [..._timeline.clips, ...clips]);
    if (first) {
      final seconds = max(1, next.total.inMilliseconds / 1000);
      setState(() {
        _timeline = _saved = next;
        _scale = (MediaQuery.sizeOf(context).width * 1.5 / seconds).clamp(4, 60).toDouble();
      });
      _player.timeline = next;
    } else {
      _edit(next);
    }
    for (final c in clips) {
      if (!c.isPhoto) unawaited(_loadThumbs(c));
    }
  }

  Future<TimelineClip> _read(String path) async {
    if (FileKind.of(path) == FileKind.image) {
      // Decodifica pequeno: só interessa a proporção, já com a rotação da câmera aplicada.
      final codec = await ui.instantiateImageCodec(await File(path).readAsBytes(), targetWidth: 480);
      final image = (await codec.getNextFrame()).image;
      final fit = 1920 / max(image.width, image.height);
      final size = Size(image.width * fit, image.height * fit);
      image.dispose();
      codec.dispose();
      _thumbs[path] = [ResizeImage(FileImage(File(path)), width: 160)];
      return TimelineClip(
        id: _nextId++,
        path: path,
        size: size,
        source: Duration.zero,
        end: photoLength,
        isPhoto: true,
      );
    }
    final meta = await _editor.getMetadata(EditorVideo.file(File(path)));
    if (meta.duration < minClip || meta.resolution.isEmpty) throw const FormatException();
    return TimelineClip(id: _nextId++, path: path, size: meta.resolution, source: meta.duration, end: meta.duration);
  }

  Future<void> _loadThumbs(TimelineClip c) async {
    if (_thumbs.containsKey(c.path)) return;
    try {
      final bytes = await _editor.getThumbnails(
        ThumbnailConfigs(
          video: EditorVideo.file(File(c.path)),
          outputSize: const Size.square(140),
          boxFit: ThumbnailBoxFit.cover,
          timestamps: [for (var i = 0; i < _thumbCount; i++) c.source * ((i + .5) / _thumbCount)],
          outputFormat: ThumbnailFormat.jpeg,
          maxParallelDecoders: 1, // a prévia já usa decodificadores
        ),
      );
      if (mounted) setState(() => _thumbs[c.path] = [for (final b in bytes) MemoryImage(b)]);
    } on Object catch (e) {
      debugPrint('miniaturas de ${c.path}: $e'); // só visual: a edição segue igual
    }
  }

  Future<void> _pickClips() async {
    _player.pause();
    final l = context.l10n;
    final kind = await showModalBottomSheet<FileKind>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const LineIcon(Icons.movie_rounded),
              title: Text(l.timelineAddVideos),
              onTap: () => Navigator.pop(ctx, FileKind.video),
            ),
            ListTile(
              leading: const LineIcon(Icons.image_rounded),
              title: Text(l.timelineAddPhotos),
              onTap: () => Navigator.pop(ctx, FileKind.image),
            ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;
    final picked = await pickFiles(context, kind, multiple: true);
    if (picked != null && picked.isNotEmpty && mounted) await _add(picked);
  }

  Future<void> _addMusic() async {
    _player.pause();
    final picked = await pickFiles(context, FileKind.audio, title: context.l10n.editorBackgroundMusic);
    if (picked == null || picked.isEmpty || !mounted) return;
    final path = picked.first;
    final VideoMetadata meta;
    try {
      meta = await _editor.getMetadata(EditorVideo.file(File(path)));
      if (meta.duration <= Duration.zero) throw const FormatException();
    } on Object {
      if (mounted) showSnack(context, context.l10n.timelineOpenFailed(baseName(path)));
      return;
    }
    if (!mounted) return;
    final id = _nextId++;
    _edit(
      _timeline.putSpan(
        MusicSpan(id: id, start: _insertAt, end: _timeline.total, path: path, source: meta.duration, volume: .6),
      ),
      select: () => id,
    );
  }

  /// Onde entra algo novo: no ponto atual, ou no começo se ele estiver no fim.
  Duration get _insertAt =>
      _timeline.total - _player.position < const Duration(seconds: 1) ? Duration.zero : _player.position;

  Future<void> _addOverlay() async {
    _player.pause();
    final at = _insertAt;
    final frame = await _still(at);
    if (!mounted) return;
    final image = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(
        builder: (_) => OverlayEditorPage(frame: frame, canvas: _timeline.canvas),
      ),
    );
    if (image == null || !mounted) return;
    final id = _nextId++;
    final end = at + const Duration(seconds: 3);
    _edit(
      _timeline.putSpan(
        OverlaySpan(id: id, start: at, end: end < _timeline.total ? end : _timeline.total, image: image),
      ),
      select: () => id,
    );
    _player.seek(at);
  }

  /// Quadro parado de [t], para posicionar o texto em cima.
  Future<Widget> _still(Duration t) async {
    final (i, at) = _timeline.at(t);
    final c = _timeline.clips[i];
    if (c.isPhoto) return Image.file(File(c.path), fit: BoxFit.contain, cacheWidth: 1080);
    try {
      final bytes = await _editor.getThumbnails(
        ThumbnailConfigs(
          video: EditorVideo.file(File(c.path)),
          outputSize: const Size.square(1080),
          boxFit: ThumbnailBoxFit.contain,
          timestamps: [at],
          outputFormat: ThumbnailFormat.jpeg,
          maxParallelDecoders: 1,
        ),
      );
      return Image.memory(bytes.first, fit: BoxFit.contain);
    } on Object {
      return const SizedBox.expand(); // ainda dá para escrever, sem ver o quadro
    }
  }

  // ---- exportar

  Future<void> _export() async {
    _player.pause();
    final l = context.l10n;
    final first = baseName(_timeline.clips.first.path);
    final dot = first.lastIndexOf('.');
    final name = await promptText(
      context,
      l.editorExportVideo,
      initial: '${l.editorEditedFileName(dot > 0 ? first.substring(0, dot) : first)}.mp4',
      label: l.name,
      ok: l.editorExport,
      validate: validateName,
    );
    if (name == null || !mounted) return;
    final target = await uniquePath(
      parentOf(_timeline.clips.first.path),
      name.toLowerCase().endsWith('.mp4') ? name : '$name.mp4',
    );
    if (!mounted) return;
    final exported = _timeline;
    final render = TimelineRender();
    final progress = ValueNotifier<double>(0);
    final nav = Navigator.of(context);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: Text(l.editorExportingVideo),
            content: ValueListenableBuilder(
              valueListenable: progress,
              builder: (_, p, _) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinearProgressIndicator(value: p > 0 ? p : null),
                  const SizedBox(height: 10),
                  Text('${(p * 100).round()}%'),
                ],
              ),
            ),
            actions: [TextButton(onPressed: render.cancel, child: Text(l.cancel))],
          ),
        ),
      ),
    );
    Object? error;
    try {
      await render.run(exported, target, (p) => progress.value = p);
    } on Object catch (e) {
      error = e;
    }
    nav.pop();
    if (error != null) {
      final left = File(target);
      if (left.existsSync()) await left.delete().catchError((_) => left);
      if (!render.canceled && mounted) showSnack(context, l.editorExportFailed('$error'));
      return;
    }
    _saved = exported;
    await scanMedia([target]);
    BrowserController.instance.refresh();
    if (mounted) showSnack(context, l.editorVideoSavedTo(AppState.instance.friendlyPath(target)));
  }

  Future<void> _leave() async {
    if (_saved == null || identical(_saved, _timeline)) return Navigator.pop(context);
    final l = context.l10n;
    final ok = await confirm(
      context,
      l.editorDiscardTitle,
      l.editorDiscardMessage,
      ok: l.editorDiscard,
      destructive: true,
    );
    if (ok && mounted) Navigator.pop(context);
  }

  // ---- tela

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ready = _timeline.clips.isNotEmpty;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(tooltip: l.close, icon: const LineIcon(Icons.close_rounded), onPressed: _leave),
          actions: [
            IconButton(
              tooltip: l.timelineUndo,
              icon: const LineIcon(Icons.undo_rounded),
              onPressed: _undo.isEmpty ? null : () => _restore(undo: true),
            ),
            IconButton(
              tooltip: l.timelineRedo,
              icon: const LineIcon(Icons.redo_rounded),
              onPressed: _redo.isEmpty ? null : () => _restore(undo: false),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 12),
              child: FilledButton(onPressed: ready && !_loading ? _export : null, child: Text(l.editorExport)),
            ),
          ],
        ),
        body: !ready
            ? Center(
                child: _loading
                    ? const CircularProgressIndicator()
                    : FilledButton.icon(
                        onPressed: _pickClips,
                        icon: const LineIcon(Icons.add_rounded),
                        label: Text(l.timelineAdd),
                      ),
              )
            : SafeArea(
                top: false,
                child: Column(
                  children: [
                    if (_loading) const LinearProgressIndicator(),
                    Expanded(flex: 5, child: _preview()),
                    _transport(l),
                    Expanded(flex: 3, child: _strip()),
                    _toolbar(l),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _strip() => TimelineStrip(
    timeline: _timeline,
    position: _position,
    scale: _scale,
    thumbs: _thumbs,
    selected: _selected,
    onSeek: (t) {
      _player.pause();
      _player.seek(t);
    },
    onSelect: (id) => setState(() => _selected = id),
    onMove: (from, to) => _edit(_timeline.move(from, to)),
    onPassage: _pickPassage,
    onChange: _dragging,
    onChangeEnd: _dragged,
  );

  void _toggle() => _player.playing ? _player.pause() : _player.play();

  Widget _preview() {
    final c = _player.clip;
    final video = _player.video;
    final at = _player.position;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: _timeline.canvas.aspectRatio,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggle,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (c != null && c.isPhoto)
                  Image.file(File(c.path), fit: BoxFit.contain, cacheWidth: 1080, gaplessPlayback: true)
                else if (video != null) ...[
                  if (c?.green case final g?) GreenBackdrop(g),
                  Center(
                    child: AspectRatio(
                      aspectRatio: video.value.aspectRatio,
                      child: switch (c?.green) {
                        null => VideoPlayer(video),
                        final g => GreenKeyed(green: g, child: VideoPlayer(video)),
                      },
                    ),
                  ),
                ],
                for (final s in _timeline.spans.whereType<OverlaySpan>())
                  if (at >= s.start && at < s.end) Image.memory(s.image, fit: BoxFit.fill, gaplessPlayback: true),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _transport(AppLocalizations l) => Row(
    children: [
      const SizedBox(width: 16),
      Expanded(
        child: Text(
          '${formatClock(_player.position)} / ${formatClock(_timeline.total)}',
          style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
        ),
      ),
      IconButton(
        tooltip: _player.playing ? l.timelinePause : l.timelinePlay,
        iconSize: 34,
        icon: LineIcon(_player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
        onPressed: _toggle,
      ),
      Expanded(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            IconButton(
              tooltip: l.timelineZoomOut,
              icon: const LineIcon(Icons.zoom_out_rounded),
              onPressed: () => setState(() => _scale = max(2, _scale / 1.6)),
            ),
            IconButton(
              tooltip: l.timelineZoomIn,
              icon: const LineIcon(Icons.zoom_in_rounded),
              onPressed: () => setState(() => _scale = min(240, _scale * 1.6)),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    ],
  );

  void _split() {
    _player.pause();
    final next = _timeline.split(_player.position, _nextId);
    if (next == null) return showSnack(context, context.l10n.timelineSplitHint);
    _nextId++;
    _edit(next);
  }

  Widget _toolbar(AppLocalizations l) {
    final i = _timeline.clips.indexWhere((c) => c.id == _selected);
    final clip = i < 0 ? null : _timeline.clips[i];
    final span = _timeline.spans.where((s) => s.id == _selected).firstOrNull;
    final split = (Icons.content_cut_rounded, l.timelineSplit, _split);
    final items = <(IconData, String, VoidCallback)>[
      if (clip != null) ...[
        split,
        if (!clip.isPhoto) ...[
          (Icons.speed_rounded, l.editorSpeed, () => _pickSpeed(i, clip)),
          (Icons.volume_up_rounded, l.timelineVolume, () => _clipVolume(i, clip)),
          (Icons.person_pin_rounded, l.greenTitle, () => _greenScreen(i, clip)),
        ],
        (Icons.copy_rounded, l.timelineDuplicate, () => _edit(_timeline.duplicate(i, _nextId++))),
        (Icons.delete_rounded, l.delete, () => _edit(_timeline.removeClip(i), select: () => null)),
      ] else if (span != null) ...[
        if (span is MusicSpan) (Icons.volume_up_rounded, l.timelineVolume, () => _musicVolume(span)),
        (Icons.delete_rounded, l.delete, () => _edit(_timeline.removeSpan(span.id), select: () => null)),
      ] else ...[
        (Icons.add_rounded, l.timelineAdd, _pickClips),
        split,
        (Icons.title_rounded, l.timelineText, _addOverlay),
        (Icons.library_music_rounded, l.timelineMusic, _addMusic),
        (Icons.aspect_ratio_rounded, l.timelineFormat, _pickFormat),
      ],
    ];
    return SizedBox(
      height: 68,
      child: Row(
        children: [
          for (final (icon, label, onTap) in items)
            Expanded(
              child: InkWell(
                onTap: onTap,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    LineIcon(icon),
                    const SizedBox(height: 4),
                    // Nome comprido ("Velocidade") encolhe para caber em vez de ser cortado.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _pickSpeed(int i, TimelineClip c) async {
    _player.pause();
    final speed = await pickChoice<double>(context, context.l10n.editorSpeed, c.speed, {
      for (final s in const [.25, .5, .75, 1.0, 1.5, 2.0, 4.0]) s: '$s×',
    });
    if (speed != null && mounted) _edit(_timeline.replace(i, c.copyWith(speed: speed)));
  }

  Future<void> _clipVolume(int i, TimelineClip c) async {
    _player.pause();
    final r = await pickVolume(context, c.volume);
    if (r != null && mounted) _edit(_timeline.replace(i, c.copyWith(volume: r.$1)));
  }

  Future<void> _greenScreen(int i, TimelineClip c) async {
    _player.pause();
    final frame = await _still(_player.index == i ? _player.position : _timeline.startOf(i) + c.length ~/ 2);
    if (!mounted) return;
    final r = await pickGreenScreen(context, clip: c, frame: frame, aspect: _timeline.canvas.aspectRatio);
    if (r != null && mounted) _edit(_timeline.replace(i, c.copyWith(green: () => r.$1)));
  }

  Future<void> _musicVolume(MusicSpan s) async {
    _player.pause();
    final r = await pickVolume(context, s.volume, duck: s.duck);
    if (r != null && mounted) _edit(_timeline.putSpan(s.copyWith(volume: r.$1, duck: r.$2)));
  }

  Future<void> _pickFormat() async {
    _player.pause();
    final l = context.l10n;
    final r = await pickChoice<double>(context, l.timelineFormat, _timeline.aspect ?? 0, {
      0: l.timelineFormatOriginal,
      9 / 16: '9:16',
      16 / 9: '16:9',
      1: '1:1',
      4 / 5: '4:5',
    });
    if (r != null && mounted) _edit(_timeline.copyWith(aspect: () => r == 0 ? null : r));
  }

  Future<void> _pickPassage(int i) async {
    _player.pause();
    final r = await pickPassage(context, _timeline.clips[i].passage);
    if (r == null || !mounted) return;
    _edit(_timeline.replace(i, _timeline.clips[i].copyWith(passage: () => r.$1)));
  }
}
