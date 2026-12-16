import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/notifications.dart';
import '../../core/platform_bridge.dart';
import '../../core/play_queue.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import 'music_actions.dart';

const _replayIcons = {5: Icons.replay_5_rounded, 10: Icons.replay_10_rounded, 30: Icons.replay_30_rounded};
const _forwardIcons = {5: Icons.forward_5_rounded, 10: Icons.forward_10_rounded, 30: Icons.forward_30_rounded};

/// Player de áudio (e vídeo simples). Áudio vira playlist com as músicas da mesma pasta e continua
/// tocando em segundo plano. Android e Windows (pelo fvp).
class MediaPlayer extends StatefulWidget {
  const MediaPlayer({super.key, required this.path, this.queue});
  final String path;

  /// Fila inicial (ex.: uma playlist). Sem ela, o áudio usa as músicas da mesma pasta.
  final List<String>? queue;

  static bool get supported => Platform.isAndroid || Platform.isWindows || Platform.isLinux; // PC via fvp

  @override
  State<MediaPlayer> createState() => _MediaPlayerState();
}

class _MediaPlayerState extends State<MediaPlayer> {
  late final bool _isAudio = FileKind.of(widget.path) == FileKind.audio;
  late PlayQueue _q = PlayQueue([widget.path], 0);
  VideoPlayerController? _ctrl;
  bool _ended = false;
  // Tamanho da faixa, lido uma vez por faixa: o build roda a cada tique do player e um lengthSync ali
  // travava a interface (e quebrava a tela se o arquivo sumisse no meio).
  (String, int)? _size;
  String? _error;
  (bool, int, int)? _sentMedia; // último estado enviado à MediaSession

  List<String> get _queue => _q.items;
  int get _index => _q.index;
  String get _current => _q.current;
  bool get _hasNext => _q.nextIndex() != null;

  @override
  void initState() {
    super.initState();
    audioNoisy.addListener(_onNoisy);
    final initial = widget.queue;
    if (initial != null && initial.isNotEmpty) {
      _q = PlayQueue(initial, initial.indexOf(widget.path).clamp(0, initial.length - 1));
    }
    _load(_index);
    if (_isAudio) {
      Notifications.setMediaHandler(_onMediaCommand);
      if (initial == null) {
        siblingsOfKind(widget.path).then((list) {
          if (!mounted || list.isEmpty) return;
          final i = list.indexOf(_current);
          if (i < 0) return;
          setState(() => _q = PlayQueue(list, i, repeat: _q.repeat).withShuffle(_q.shuffle));
        });
      }
    }
  }

  /// Tela de bloqueio, notificação e botões do fone.
  void _onMediaCommand(String cmd, int? positionMs) {
    final c = _ctrl;
    if (!mounted || c == null) return;
    switch (cmd) {
      case 'play':
        if (!c.value.isPlaying) _togglePlay(c.value);
      case 'pause' || 'stop':
        c.pause();
      case 'next':
        _next();
      case 'previous':
        _previous();
      case 'seek':
        c.seekTo(Duration(milliseconds: positionMs ?? 0));
        _sentMedia = null;
    }
  }

  void _syncMedia(VideoPlayerValue v) {
    if (!_isAudio || !v.isInitialized) return;
    final key = (v.isPlaying, _index, v.duration.inMilliseconds);
    if (key == _sentMedia) return; // o sistema extrapola a posição; só manda quando algo muda
    _sentMedia = key;
    Notifications.media(
      title: baseName(_current),
      artist: _queue.length > 1 ? context.l10n.viewerTrackOf(_index + 1, _queue.length) : 'Nexa Files',
      playing: v.isPlaying,
      duration: v.duration,
      position: v.position,
    );
  }

  void _next() {
    final n = _q.nextIndex();
    if (n != null) _load(n);
  }

  void _load(int i) {
    final old = _ctrl;
    final c = VideoPlayerController.file(
      File(_queue[i]),
      videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: _isAudio),
    );
    setState(() {
      _q = _q.jump(i);
      _ctrl = c;
      _ended = false;
      _error = null;
    });
    old?.dispose();
    final path = _queue[i];
    File(path).length().then((n) {
      if (mounted && path == _current) setState(() => _size = (path, n));
    }, onError: (_) {});
    c.addListener(() => _onTick(c));
    c.initialize().then((_) => c.play()).catchError((Object e) {
      if (!mounted || !identical(c, _ctrl)) return; // já trocou de faixa
      setState(() => _error = context.l10n.viewerUnsupportedFormat);
      final n = _q.nextIndex();
      if (_isAudio && n != null && n != _index) return _load(n); // pula a faixa ruim
      // Nada mais para tocar: a tela de bloqueio não pode seguir mostrando a faixa anterior.
      if (_sentMedia != null) {
        _sentMedia = null;
        Notifications.mediaStop();
      }
    });
  }

  void _onTick(VideoPlayerController c) {
    if (!mounted || !identical(c, _ctrl)) return;
    final v = c.value;
    final finished = v.isInitialized && !v.isPlaying && v.duration > Duration.zero && v.position >= v.duration;
    if (finished && !_ended) {
      _ended = true;
      final n = _isAudio ? _q.nextIndex(auto: true) : null;
      if (n == _index) {
        _ended = false;
        c.seekTo(Duration.zero).then((_) => c.play());
      } else if (n != null) {
        return _load(n);
      }
    }
    _syncMedia(v);
    setState(() {});
  }

  void _previous() {
    final pos = _ctrl?.value.position ?? Duration.zero;
    // Como nos players comuns: depois de 3 s, "anterior" volta ao início da faixa.
    final p = _q.previousIndex();
    if (pos > const Duration(seconds: 3) || p == null) {
      _ctrl?.seekTo(Duration.zero);
    } else {
      _load(p);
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
    if (_isAudio) {
      Notifications.setMediaHandler(null);
      Notifications.mediaStop();
    }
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
        title: Text(
          _isAudio ? context.l10n.viewerNowPlaying : baseName(_current),
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          if (_isAudio) ...[
            IconButton(
              tooltip: context.l10n.viewerQueue,
              icon: const Icon(Icons.queue_music_rounded),
              onPressed: _showQueue,
            ),
            PopupMenuButton<String>(
              tooltip: context.l10n.viewerMoreOptions,
              onSelected: (a) => switch (a) {
                'playlists' => _openPlaylists(),
                'add' => addToPlaylist(context, [_current]),
                _ => setAsRingtone(context, _current),
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'playlists', child: Text(context.l10n.viewerPlaylists)),
                PopupMenuItem(value: 'add', child: Text(context.l10n.viewerAddToPlaylist)),
                PopupMenuItem(value: 'ringtone', child: Text(context.l10n.viewerSetAsRingtone)),
              ],
            ),
          ],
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
        _queue.length > 1
            ? context.l10n.viewerTrackOf(_index + 1, _queue.length)
            : _size?.$1 == _current
            ? formatBytes(_size!.$2)
            : '',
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
                if (_isAudio)
                  IconButton(
                    tooltip: _q.shuffle ? context.l10n.viewerShuffleOn : context.l10n.viewerShuffleOff,
                    color: _q.shuffle ? scheme.primary : fg,
                    icon: const Icon(Icons.shuffle_rounded),
                    onPressed: () => setState(() => _q = _q.withShuffle(!_q.shuffle)),
                  ),
                IconButton(
                  color: fg,
                  tooltip: playlist ? context.l10n.viewerPrevious : context.l10n.viewerSeekBack(step),
                  icon: Icon(playlist ? Icons.skip_previous_rounded : _replayIcons[step] ?? Icons.replay_rounded),
                  onPressed: playlist ? _previous : () => _ctrl!.seekTo(v.position - Duration(seconds: step)),
                ),
                IconButton.filled(
                  iconSize: 36,
                  tooltip: v.isPlaying ? context.l10n.viewerPause : context.l10n.viewerPlay,
                  icon: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  onPressed: () => _togglePlay(v),
                ),
                IconButton(
                  color: fg,
                  tooltip: playlist ? context.l10n.viewerNextTrack : context.l10n.viewerSeekForward(step),
                  icon: Icon(playlist ? Icons.skip_next_rounded : _forwardIcons[step] ?? Icons.forward_rounded),
                  onPressed: !playlist
                      ? () => _ctrl!.seekTo(v.position + Duration(seconds: step))
                      : _hasNext
                      ? _next
                      : null,
                ),
                if (_isAudio)
                  IconButton(
                    tooltip: switch (_q.repeat) {
                      LoopMode.off => context.l10n.viewerRepeatOff,
                      LoopMode.all => context.l10n.viewerRepeatAll,
                      LoopMode.one => context.l10n.viewerRepeatOne,
                    },
                    color: _q.repeat == LoopMode.off ? fg : scheme.primary,
                    icon: Icon(_q.repeat == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded),
                    onPressed: () => setState(() => _q = _q.cycleRepeat()),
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

  Future<void> _openPlaylists() async {
    final p = await pickPlaylist(context);
    if (p == null || !mounted) return;
    final files = [
      for (final f in p.paths)
        if (File(f).existsSync()) f,
    ];
    if (files.isEmpty) return showSnack(context, context.l10n.viewerPlaylistEmpty(p.name));
    setState(() => _q = PlayQueue(files, 0, repeat: _q.repeat).withShuffle(_q.shuffle));
    _load(_q.index);
  }

  /// Fila editável: tocar, arrastar para reordenar, deslizar para remover, salvar como playlist.
  void _showQueue() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        void edit(PlayQueue next) {
          final changedCurrent = next.current != _current;
          setState(() => _q = next);
          setSheet(() {});
          if (changedCurrent) _load(next.index);
        }

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          builder: (ctx, scroll) => Column(
            children: [
              ListTile(
                title: Text(
                  ctx.l10n.viewerQueueTitle(ctx.l10n.nTracks(_queue.length)),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                trailing: TextButton.icon(
                  icon: const Icon(Icons.playlist_add_rounded),
                  label: Text(ctx.l10n.save),
                  onPressed: () => addToPlaylist(ctx, [..._queue]),
                ),
              ),
              Expanded(
                child: ReorderableListView.builder(
                  scrollController: scroll,
                  itemCount: _queue.length,
                  onReorderItem: (from, to) => edit(_q.move(from, to)),
                  itemBuilder: (ctx, i) => Dismissible(
                    key: ValueKey('${_queue[i]}#$i'),
                    // A última faixa não sai: a fila nunca fica vazia.
                    direction: _queue.length > 1 ? DismissDirection.endToStart : DismissDirection.none,
                    onDismissed: (_) => edit(_q.removeAt(i)),
                    background: Container(
                      color: Theme.of(ctx).colorScheme.errorContainer,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      child: const Icon(Icons.delete_rounded),
                    ),
                    child: ListTile(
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
              ),
            ],
          ),
        );
      },
    ),
  );
}
