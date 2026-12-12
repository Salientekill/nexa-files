import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/platform_bridge.dart';

const _replayIcons = {5: Icons.replay_5_rounded, 10: Icons.replay_10_rounded, 30: Icons.replay_30_rounded};
const _forwardIcons = {5: Icons.forward_5_rounded, 10: Icons.forward_10_rounded, 30: Icons.forward_30_rounded};

/// Player de áudio (e vídeo simples). Áudio vira playlist com as músicas da mesma pasta e continua
/// tocando em segundo plano. Android e Windows (pelo fvp).
class MediaPlayer extends StatefulWidget {
  const MediaPlayer({super.key, required this.path});
  final String path;

  static bool get supported => Platform.isAndroid || Platform.isWindows; // Windows via fvp

  @override
  State<MediaPlayer> createState() => _MediaPlayerState();
}

class _MediaPlayerState extends State<MediaPlayer> {
  late final bool _isAudio = FileKind.of(widget.path) == FileKind.audio;
  List<String> _queue = const [];
  int _index = 0;
  VideoPlayerController? _ctrl;
  bool _ended = false;
  String? _error;

  String get _current => _queue.isEmpty ? widget.path : _queue[_index];
  bool get _hasNext => _index < _queue.length - 1;

  @override
  void initState() {
    super.initState();
    _queue = [widget.path];
    audioNoisy.addListener(_onNoisy);
    _load(0);
    if (_isAudio) {
      siblingsOfKind(widget.path).then((list) {
        if (!mounted) return;
        setState(() {
          _queue = list;
          _index = list.indexOf(widget.path);
        });
      });
    }
  }

  void _load(int i) {
    final old = _ctrl;
    final c = VideoPlayerController.file(
      File(_queue[i]),
      videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: _isAudio),
    );
    setState(() {
      _index = i;
      _ctrl = c;
      _ended = false;
      _error = null;
    });
    old?.dispose();
    c.addListener(() => _onTick(c));
    c.initialize().then((_) => c.play()).catchError((Object e) {
      if (!mounted || !identical(c, _ctrl)) return; // já trocou de faixa
      setState(() => _error = 'Formato não suportado pelo player embutido.');
      if (_isAudio && _hasNext) _load(_index + 1); // pula a faixa ruim
    });
  }

  void _onTick(VideoPlayerController c) {
    if (!mounted || !identical(c, _ctrl)) return;
    final v = c.value;
    final finished = v.isInitialized && !v.isPlaying && v.duration > Duration.zero && v.position >= v.duration;
    if (finished && !_ended) {
      _ended = true;
      if (_isAudio && _hasNext) return _load(_index + 1);
    }
    setState(() {});
  }

  void _previous() {
    final pos = _ctrl?.value.position ?? Duration.zero;
    // Como nos players comuns: depois de 3 s, "anterior" volta ao início da faixa.
    if (pos > const Duration(seconds: 3) || _index == 0) {
      _ctrl?.seekTo(Duration.zero);
    } else {
      _load(_index - 1);
    }
  }

  void _togglePlay(VideoPlayerValue v) {
    if (v.isPlaying) return _ctrl!.pause().ignore();
    if (_ended) {
      _ended = false;
      _ctrl!.seekTo(Duration.zero);
    }
    _ctrl!.play();
  }

  void _onNoisy() {
    if (AppState.instance.settings.pauseOnNoisy) _ctrl?.pause();
  }

  @override
  void dispose() {
    audioNoisy.removeListener(_onNoisy);
    _ctrl?.dispose();
    super.dispose();
  }

  String _time(Duration d) {
    final s = d.inSeconds;
    String two(int v) => v.toString().padLeft(2, '0');
    return s >= 3600 ? '${s ~/ 3600}:${two(s % 3600 ~/ 60)}:${two(s % 60)}' : '${s ~/ 60}:${two(s % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final v = _ctrl!.value;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: _isAudio ? scheme.surface : Colors.black,
      appBar: AppBar(
        backgroundColor: _isAudio ? null : Colors.black,
        foregroundColor: _isAudio ? null : Colors.white,
        title: Text(_isAudio ? 'Tocando agora' : baseName(_current), style: const TextStyle(fontSize: 16)),
        actions: [
          if (_isAudio && _queue.length > 1)
            IconButton(tooltip: 'Playlist', icon: const Icon(Icons.queue_music_rounded), onPressed: _showQueue),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: _error != null
                  ? Text(_error!, style: TextStyle(color: _isAudio ? null : Colors.white))
                  : !v.isInitialized
                  ? const CircularProgressIndicator()
                  : _isAudio
                  ? _audioArt(scheme)
                  : GestureDetector(
                      onTap: () => _togglePlay(v),
                      child: AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(_ctrl!)),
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
        child: Text(baseName(_current), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
      ),
      Text(
        _queue.length > 1 ? 'Faixa ${_index + 1} de ${_queue.length}' : formatBytes(File(_current).lengthSync()),
        style: TextStyle(color: scheme.onSurfaceVariant),
      ),
    ],
  );

  Widget _controls(VideoPlayerValue v, ColorScheme scheme) {
    final fg = _isAudio ? scheme.onSurface : Colors.white;
    final max = v.duration.inMilliseconds.toDouble();
    final playlist = _isAudio && _queue.length > 1;
    final step = AppState.instance.settings.doubleTapSeek; // mesmo salto do toque duplo no player de vídeo
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          children: [
            Slider(
              value: v.position.inMilliseconds.clamp(0, max).toDouble(),
              max: max <= 0 ? 1 : max,
              onChanged: (ms) => _ctrl!.seekTo(Duration(milliseconds: ms.round())),
            ),
            Row(
              children: [
                Text(_time(v.position), style: TextStyle(color: fg)),
                const Spacer(),
                IconButton(
                  color: fg,
                  tooltip: playlist ? 'Anterior' : 'Voltar $step s',
                  icon: Icon(playlist ? Icons.skip_previous_rounded : _replayIcons[step] ?? Icons.replay_rounded),
                  onPressed: playlist ? _previous : () => _ctrl!.seekTo(v.position - Duration(seconds: step)),
                ),
                IconButton.filled(
                  iconSize: 36,
                  tooltip: v.isPlaying ? 'Pausar' : 'Tocar',
                  icon: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  onPressed: () => _togglePlay(v),
                ),
                IconButton(
                  color: fg,
                  tooltip: playlist ? 'Próxima' : 'Avançar $step s',
                  icon: Icon(playlist ? Icons.skip_next_rounded : _forwardIcons[step] ?? Icons.forward_rounded),
                  onPressed: !playlist
                      ? () => _ctrl!.seekTo(v.position + Duration(seconds: step))
                      : _hasNext
                      ? () => _load(_index + 1)
                      : null,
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

  void _showQueue() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (ctx, scroll) => ListView.builder(
        controller: scroll,
        itemCount: _queue.length,
        itemBuilder: (ctx, i) => ListTile(
          leading: Icon(i == _index ? Icons.equalizer_rounded : Icons.music_note_rounded),
          title: Text(baseName(_queue[i]), maxLines: 1, overflow: TextOverflow.ellipsis),
          selected: i == _index,
          onTap: () {
            Navigator.pop(ctx);
            if (i != _index) _load(i);
          },
        ),
      ),
    ),
  );
}
