import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';

/// Player de vídeo e áudio. No Windows o video_player não tem implementação oficial,
/// então lá a mídia abre no player do sistema.
class MediaPlayer extends StatefulWidget {
  const MediaPlayer({super.key, required this.path});
  final String path;

  static bool get supported => Platform.isAndroid;

  @override
  State<MediaPlayer> createState() => _MediaPlayerState();
}

class _MediaPlayerState extends State<MediaPlayer> {
  late final VideoPlayerController _ctrl = VideoPlayerController.file(File(widget.path));
  String? _error;

  bool get _isAudio => FileKind.of(widget.path) == FileKind.audio;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() => setState(() {}));
    _ctrl.initialize().then((_) => _ctrl.play()).catchError((Object e) {
      if (mounted) setState(() => _error = 'Formato não suportado pelo player embutido.');
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String _time(Duration d) {
    final s = d.inSeconds;
    String two(int v) => v.toString().padLeft(2, '0');
    return s >= 3600 ? '${s ~/ 3600}:${two(s % 3600 ~/ 60)}:${two(s % 60)}' : '${s ~/ 60}:${two(s % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final v = _ctrl.value;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: _isAudio ? scheme.surface : Colors.black,
      appBar: AppBar(
        backgroundColor: _isAudio ? null : Colors.black,
        foregroundColor: _isAudio ? null : Colors.white,
        title: Text(baseName(widget.path), style: const TextStyle(fontSize: 16)),
      ),
      body: _error != null
          ? Center(
              child: Text(_error!, style: TextStyle(color: _isAudio ? null : Colors.white)),
            )
          : Column(
              children: [
                Expanded(
                  child: Center(
                    child: !v.isInitialized
                        ? const CircularProgressIndicator()
                        : _isAudio
                        ? _audioArt(scheme)
                        : GestureDetector(
                            onTap: () => v.isPlaying ? _ctrl.pause() : _ctrl.play(),
                            child: AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(_ctrl)),
                          ),
                  ),
                ),
                if (v.isInitialized) _controls(v, scheme),
              ],
            ),
    );
  }

  Widget _audioArt(ColorScheme scheme) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 200,
        height: 200,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          gradient: LinearGradient(colors: [scheme.primary, scheme.tertiary]),
        ),
        child: Icon(Icons.music_note_rounded, size: 96, color: scheme.onPrimary),
      ),
      const SizedBox(height: 24),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Text(baseName(widget.path), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
      ),
      Text(formatBytes(File(widget.path).lengthSync()), style: TextStyle(color: scheme.onSurfaceVariant)),
    ],
  );

  Widget _controls(VideoPlayerValue v, ColorScheme scheme) {
    final fg = _isAudio ? scheme.onSurface : Colors.white;
    final max = v.duration.inMilliseconds.toDouble();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          children: [
            Slider(
              value: v.position.inMilliseconds.clamp(0, max).toDouble(),
              max: max <= 0 ? 1 : max,
              onChanged: (ms) => _ctrl.seekTo(Duration(milliseconds: ms.round())),
            ),
            Row(
              children: [
                Text(_time(v.position), style: TextStyle(color: fg)),
                const Spacer(),
                IconButton(
                  color: fg,
                  icon: const Icon(Icons.replay_10_rounded),
                  onPressed: () => _ctrl.seekTo(v.position - const Duration(seconds: 10)),
                ),
                IconButton.filled(
                  iconSize: 36,
                  icon: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  onPressed: () => v.isPlaying ? _ctrl.pause() : _ctrl.play(),
                ),
                IconButton(
                  color: fg,
                  icon: const Icon(Icons.forward_10_rounded),
                  onPressed: () => _ctrl.seekTo(v.position + const Duration(seconds: 10)),
                ),
                const Spacer(),
                Text(_time(v.duration), style: TextStyle(color: fg)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
