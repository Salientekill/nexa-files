import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:pro_video_editor/pro_video_editor.dart';

import '../../../core/timeline.dart';
import 'green_screen.dart' show chromaKeyOf;

/// Exporta um [Timeline] em mp4. Transições só funcionam entre trechos do mesmo tamanho, então fotos, vídeos de
/// outro formato e trechos com fundo verde viram antes um trecho temporário do tamanho do quadro.
class TimelineRender {
  final _editor = ProVideoEditor.instance;
  final _id = DateTime.now().microsecondsSinceEpoch.toString();
  String? _running;
  bool canceled = false;

  void cancel() {
    canceled = true;
    if (_running case final id?) _editor.cancel(id);
  }

  Future<void> run(Timeline t, String target, void Function(double) onProgress) async {
    final canvas = t.canvas;
    final tmp = await Directory.systemTemp.createTemp('nexa_video');
    try {
      final odd = [
        for (final c in t.clips)
          if (c.isPhoto || c.green != null || !_fits(c.size, canvas)) c,
      ];
      final steps = odd.length + 1;
      final ready = <int, String>{};
      for (final (i, c) in odd.indexed) {
        final out = '${tmp.path}/$i.mp4';
        final behind = await _backdrop(c, canvas, tmp.path);
        await _step('$_id-$i', (p) => onProgress((i + p) / steps), (id) => _normalize(c, canvas, out, id, behind));
        ready[c.id] = out;
      }
      final music = await _music(t);
      final fps = await _frameRate(t);
      await _step(_id, (p) => onProgress((odd.length + p) / steps), (id) {
        return _editor.renderVideoToFile(
          target,
          VideoRenderData(
            id: id,
            // Gravações de tela quase não têm quadros com a imagem parada: sem preencher, a transição não aparece.
            constantFrameRate: fps,
            videoSegments: [for (final (i, c) in t.clips.indexed) _segment(t, i, c, ready[c.id])],
            imageLayers: _overlays(t),
            audioTracks: music,
          ),
        );
      });
    } finally {
      await tmp.delete(recursive: true).catchError((_) => tmp); // sobras no cache são limpas pelo sistema
    }
  }

  Future<void> _step(String id, void Function(double) onProgress, Future<void> Function(String id) work) async {
    if (canceled) throw const RenderCanceledException();
    _running = id;
    final sub = _editor.progressStreamById(id).listen((p) => onProgress(p.progress));
    try {
      await work(id);
    } finally {
      _running = null;
      await sub.cancel();
    }
    if (canceled) throw const RenderCanceledException();
  }

  Future<int> _frameRate(Timeline t) async {
    for (final path in {
      for (final c in t.clips)
        if (!c.isPhoto) c.path,
    }) {
      final meta = await _editor.getMetadata(EditorVideo.file(File(path)));
      if ((meta.frameRate ?? 0) > 45) return 60;
    }
    return 30;
  }

  static bool _fits(Size a, Size b) => (a.width - b.width).abs() <= 1 && (a.height - b.height).abs() <= 1;

  Future<void> _normalize(TimelineClip c, Size canvas, String out, String id, VideoLayer? behind) => c.isPhoto
      ? _editor.renderStopMotionToFile(
          out,
          StopMotionRenderData(
            id: id,
            frameRate: 30,
            resolution: canvas,
            frames: [StopMotionFrame(image: EditorLayerImage.file(File(c.path)), duration: c.length)],
          ),
        )
      : _editor.renderVideoToFile(
          out,
          VideoRenderData(
            id: id,
            composition: VideoComposition(
              canvasSize: canvas,
              backgroundColor: c.green?.fill ?? const Color(0xFF000000),
              layers: [
                ?behind,
                VideoLayer(
                  clips: [VideoSegment(video: EditorVideo.file(File(c.path)), startTime: c.start, endTime: c.end)],
                  transform: SegmentTransform(offset: Offset.zero, size: canvas, fit: SegmentFit.contain),
                  chromaKey: switch (c.green) {
                    null => null,
                    final g => chromaKeyOf(g),
                  },
                ),
              ],
            ),
          ),
        );

  /// Camada atrás do fundo verde: o vídeo repetido até cobrir o trecho, ou a foto virada em vídeo.
  Future<VideoLayer?> _backdrop(TimelineClip c, Size canvas, String tmp) async {
    final g = c.green, path = g?.backdrop;
    if (g == null || path == null || c.isPhoto) return null;
    final need = c.end - c.start;
    final transform = SegmentTransform(offset: Offset.zero, size: canvas, fit: SegmentFit.cover);
    if (g.length > Duration.zero) {
      final video = EditorVideo.file(File(path));
      return VideoLayer(
        transform: transform,
        clips: [
          for (final used in g.loops(need))
            VideoSegment(video: video, startTime: Duration.zero, endTime: used, volume: 0),
        ],
      );
    }
    final out = '$tmp/fundo${c.id}.mp4';
    final photo = await _cover(path, canvas);
    await _step('$_id-fundo${c.id}', (_) {}, (id) {
      return _editor.renderStopMotionToFile(
        out,
        StopMotionRenderData(
          id: id,
          frameRate: 30,
          resolution: canvas,
          frames: [StopMotionFrame(image: EditorLayerImage.memory(photo), duration: need)],
        ),
      );
    });
    return VideoLayer(
      transform: transform,
      clips: [VideoSegment(video: EditorVideo.file(File(out)))],
    );
  }

  /// A foto cortada para encher o quadro, sem esticar.
  static Future<Uint8List> _cover(String path, Size canvas) async {
    final buffer = await ImmutableBuffer.fromFilePath(path);
    final codec = await instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (w, h) {
        final scale = max(canvas.width / w, canvas.height / h);
        return TargetImageSize(width: (w * scale).ceil(), height: (h * scale).ceil());
      },
    );
    final image = (await codec.getNextFrame()).image;
    final recorder = PictureRecorder();
    Canvas(recorder)
        .drawImage(image, Offset((canvas.width - image.width) / 2, (canvas.height - image.height) / 2), Paint());
    final picture = recorder.endRecording();
    final out = await picture.toImage(canvas.width.round(), canvas.height.round());
    try {
      return (await out.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List();
    } finally {
      for (final d in [image.dispose, codec.dispose, picture.dispose, out.dispose]) {
        d();
      }
    }
  }

  VideoSegment _segment(Timeline t, int i, TimelineClip c, String? ready) {
    final passage = t.passageAfter(i);
    return VideoSegment(
      video: EditorVideo.file(File(ready ?? c.path)),
      // O trecho temporário já vem cortado.
      startTime: ready == null ? c.start : null,
      endTime: ready == null ? c.end : null,
      playbackSpeed: c.speed == 1 ? null : c.speed,
      volume: c.volume == 1 ? null : c.volume,
      transition: passage == null ? null : ClipTransition(type: passage.type, duration: passage.length),
    );
  }

  /// Começo e fim no vídeo exportado; null = ficou todo depois do fim.
  static (Duration, Duration)? _range(Timeline t, TimelineSpan s) {
    final start = t.toOutput(s.start), end = t.toOutput(s.end < t.total ? s.end : t.total);
    return start < end ? (start, end) : null;
  }

  List<ImageLayer> _overlays(Timeline t) => [
    for (final s in t.spans.whereType<OverlaySpan>())
      if (_range(t, s) case (final start, final end))
        ImageLayer(image: EditorLayerImage.memory(s.image), startTime: start, endTime: end),
  ];

  Future<List<VideoAudioTrack>> _music(Timeline t) async {
    final spans = t.spans.whereType<MusicSpan>().toList();
    if (spans.isEmpty) return const [];
    final length = t.toOutput(t.total);
    final curve = spans.any((s) => s.duck)
        ? await const AudioDucking().analyze(await _voices(t), videoDuration: length)
        : null;
    return [
      for (final s in spans)
        if (_range(t, s) case (final start, final end))
          VideoAudioTrack(
            path: s.path,
            volume: s.volume,
            loop: true,
            startTime: start,
            endTime: end,
            fadeOutDuration: end - start > const Duration(seconds: 4) ? const Duration(seconds: 2) : Duration.zero,
            volumeCurve: s.duck ? curve : null,
          ),
    ];
  }

  /// O som dos vídeos, na posição em que toca no resultado.
  Future<List<VideoAudioTrack>> _voices(Timeline t) async {
    final audible = <String, bool>{};
    final voices = <VideoAudioTrack>[];
    for (final (i, c) in t.clips.indexed) {
      if (c.isPhoto || c.volume == 0) continue;
      if (!(audible[c.path] ??= await _editor.hasAudioTrack(EditorVideo.file(File(c.path))))) continue;
      final start = t.toOutput(t.startOf(i));
      voices.add(
        VideoAudioTrack(
          path: c.path,
          volume: c.volume,
          playbackSpeed: c.speed,
          audioStartTime: c.start,
          audioEndTime: c.end,
          startTime: start,
          endTime: start + c.length,
        ),
      );
    }
    return voices;
  }
}
