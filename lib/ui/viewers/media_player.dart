import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/lyrics.dart';
import '../../core/fs.dart';
import '../../core/play_queue.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import 'music_actions.dart';
import 'now_playing.dart';
import 'player_menu.dart';
import 'video_controls.dart' show playbackSpeeds;
import '../widgets/line_icon.dart';

const _replayIcons = {5: Icons.replay_5_rounded, 10: Icons.replay_10_rounded, 30: Icons.replay_30_rounded};
const _forwardIcons = {5: Icons.forward_5_rounded, 10: Icons.forward_10_rounded, 30: Icons.forward_30_rounded};

/// Tela do player de áudio. A música em si fica em [NowPlaying]: sair daqui não para o som.
class MediaPlayer extends StatefulWidget {
  const MediaPlayer({super.key, this.path, this.queue});

  /// Música a tocar; null abre a que já está tocando (mini player).
  final String? path;

  /// Fila inicial (ex.: uma playlist). Sem ela, o áudio usa as músicas da mesma pasta.
  final List<String>? queue;

  static bool get supported => Platform.isAndroid || Platform.isWindows || Platform.isLinux; // PC via fvp

  @override
  State<MediaPlayer> createState() => _MediaPlayerState();
}

class _MediaPlayerState extends State<MediaPlayer> {
  final _np = NowPlaying.instance;
  bool _showLyrics = false;
  final _lineKey = GlobalKey();
  int _line = -1;
  // Tamanho da faixa, lido uma vez por faixa: o build roda a cada tique do player e um lengthSync ali
  // travava a interface (e quebrava a tela se o arquivo sumisse no meio).
  (String, int)? _size;
  String? _sizing;

  String _sizeText() {
    final path = _current;
    if (_size?.$1 == path) return formatBytes(_size!.$2);
    if (_sizing != path) {
      _sizing = path;
      File(path).length().then((n) {
        if (mounted && path == _current) setState(() => _size = (path, n));
      }, onError: (_) {});
    }
    return '';
  }

  PlayQueue get _q => _np.queue!;
  List<String> get _queue => _q.items;
  int get _index => _q.index;
  String get _current => _q.current;
  bool get _hasNext => _q.nextIndex() != null;

  @override
  void initState() {
    super.initState();
    final path = widget.path;
    if (path != null) _np.open(path, list: widget.queue);
    _np.addListener(_changed);
    _np.cover(true);
  }

  void _changed() {
    if (!_np.active) return Navigator.of(context).maybePop().ignore();
    setState(() {});
  }

  @override
  void dispose() {
    _np.removeListener(_changed);
    _np.cover(false);
    super.dispose();
  }

  String _time(Duration d) {
    final s = d.inSeconds;
    String two(int v) => v.toString().padLeft(2, '0');
    return s >= 3600 ? '${s ~/ 3600}:${two(s % 3600 ~/ 60)}:${two(s % 60)}' : '${s ~/ 60}:${two(s % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = _np.ctrl;
    if (c == null) return const Scaffold();
    final v = c.value;
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.viewerNowPlaying, style: const TextStyle(fontSize: 16)),
        actions: [
          if (_np.lyrics.isNotEmpty)
            IconButton(
              tooltip: l.viewerLyrics,
              isSelected: _showLyrics,
              icon: const LineIcon(Icons.lyrics_outlined),
              selectedIcon: const LineIcon(Icons.lyrics_rounded),
              onPressed: () => setState(() => _showLyrics = !_showLyrics),
            ),
          IconButton(tooltip: l.viewerQueue, icon: const LineIcon(Icons.queue_music_rounded), onPressed: _showQueue),
          PopupMenuButton<String>(
            tooltip: l.viewerMoreOptions,
            onSelected: (a) => switch (a) {
              'sleep' => _pickSleep(),
              'audio' => showAudioSheet(context, preset: _np.eq, boost: _np.boost, onChange: _np.setAudio),
              'playlists' => _openPlaylists(),
              'add' => addToPlaylist(context, [_current]),
              'stop' => _np.stop(),
              _ => setAsRingtone(context, _current),
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'sleep',
                child: Text(_np.sleeping ? '${l.viewerSleepTimer} · ${l.viewerActive}' : l.viewerSleepTimer),
              ),
              PopupMenuItem(value: 'audio', child: Text(l.viewerEqualizer)),
              PopupMenuItem(value: 'playlists', child: Text(l.viewerPlaylists)),
              PopupMenuItem(value: 'add', child: Text(l.viewerAddToPlaylist)),
              PopupMenuItem(value: 'ringtone', child: Text(l.viewerSetAsRingtone)),
              PopupMenuItem(value: 'stop', child: Text(l.viewerStopMusic)),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: _np.error != null
                  ? Text(_np.error!)
                  : !v.isInitialized
                  ? const CircularProgressIndicator()
                  : _showLyrics && _np.lyrics.isNotEmpty
                  ? _lyricsView(v.position, scheme)
                  : _audioArt(scheme),
            ),
          ),
          if (v.isInitialized) _controls(c, v, scheme),
        ],
      ),
    );
  }

  Future<void> _pickSleep() async {
    final m = await pickSleepTimer(context, active: _np.sleeping, endLabel: context.l10n.viewerSleepEndOfTrack);
    if (m != null) _np.setSleep(m);
  }

  /// Letra: a linha atual fica destacada e no meio da tela (letra sincronizada).
  Widget _lyricsView(Duration pos, ColorScheme scheme) {
    final lines = _np.lyrics;
    final synced = lines.first.at != null;
    final current = synced ? lyricIndexAt(lines, pos) : -1;
    if (current != _line) {
      _line = current;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _lineKey.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .4, duration: const Duration(milliseconds: 300));
      });
    }
    final style = Theme.of(context).textTheme.titleMedium;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        children: [
          for (final (i, line) in lines.indexed)
            Padding(
              key: i == current ? _lineKey : null,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: GestureDetector(
                // Tocar numa linha sincronizada pula para ela.
                onTap: line.at == null ? null : () => _np.ctrl?.seekTo(line.at!),
                child: Text(
                  line.text,
                  textAlign: TextAlign.center,
                  style: !synced
                      ? style
                      : i == current
                      ? style?.copyWith(color: scheme.primary, fontWeight: FontWeight.w700)
                      : style?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _audioArt(ColorScheme scheme) {
    final art = _np.art;
    final text = Theme.of(context).textTheme;
    final sub = _np.subtitle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: art != null
              ? Image.memory(art, width: 260, height: 260, fit: BoxFit.cover, gaplessPlayback: true)
              : Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [scheme.primary, scheme.tertiary])),
                  child: LineIcon(Icons.music_note_rounded, size: 96, color: scheme.onPrimary),
                ),
        ),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(_np.title, textAlign: TextAlign.center, style: text.titleLarge),
        ),
        if (sub != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
            child: Text(
              sub,
              textAlign: TextAlign.center,
              style: text.titleSmall?.copyWith(color: scheme.primary),
            ),
          ),
        Text(
          _queue.length > 1 ? context.l10n.viewerTrackOf(_index + 1, _queue.length) : _sizeText(),
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _controls(VideoPlayerController c, VideoPlayerValue v, ColorScheme scheme) {
    final fg = scheme.onSurface;
    final max = v.duration.inMilliseconds.toDouble();
    final playlist = _queue.length > 1;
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
              onChanged: (ms) => c.seekTo(Duration(milliseconds: ms.round())),
            ),
            // Tempos e velocidade embaixo da barra; os 5 botões simétricos, com tocar/pausar no centro.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(_time(v.position), style: TextStyle(color: fg)),
                  ),
                  PopupMenuButton<double>(
                    tooltip: context.l10n.viewerSpeed,
                    initialValue: _np.speed,
                    onSelected: _np.setSpeed,
                    itemBuilder: (_) => [for (final s in playbackSpeeds) PopupMenuItem(value: s, child: Text('${s}x'))],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '${_np.speed}x',
                        style: TextStyle(fontWeight: FontWeight.w700, color: _np.speed == 1 ? fg : scheme.primary),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _time(v.duration),
                      textAlign: TextAlign.end,
                      style: TextStyle(color: fg),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  tooltip: _q.shuffle ? context.l10n.viewerShuffleOn : context.l10n.viewerShuffleOff,
                  color: _q.shuffle ? scheme.primary : fg,
                  icon: const LineIcon(Icons.shuffle_rounded),
                  onPressed: () => _np.setQueue(_q.withShuffle(!_q.shuffle)),
                ),
                IconButton(
                  color: fg,
                  tooltip: playlist ? context.l10n.viewerPrevious : context.l10n.viewerSeekBack(step),
                  icon: LineIcon(playlist ? Icons.skip_previous_rounded : _replayIcons[step] ?? Icons.replay_rounded),
                  onPressed: playlist ? _np.previous : () => c.seekTo(v.position - Duration(seconds: step)),
                ),
                IconButton.filled(
                  iconSize: 36,
                  tooltip: v.isPlaying ? context.l10n.viewerPause : context.l10n.viewerPlay,
                  icon: LineIcon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  onPressed: _np.toggle,
                ),
                IconButton(
                  color: fg,
                  tooltip: playlist ? context.l10n.viewerNextTrack : context.l10n.viewerSeekForward(step),
                  icon: LineIcon(playlist ? Icons.skip_next_rounded : _forwardIcons[step] ?? Icons.forward_rounded),
                  onPressed: !playlist
                      ? () => c.seekTo(v.position + Duration(seconds: step))
                      : _hasNext
                      ? _np.next
                      : null,
                ),
                IconButton(
                  tooltip: switch (_q.repeat) {
                    LoopMode.off => context.l10n.viewerRepeatOff,
                    LoopMode.all => context.l10n.viewerRepeatAll,
                    LoopMode.one => context.l10n.viewerRepeatOne,
                  },
                  color: _q.repeat == LoopMode.off ? fg : scheme.primary,
                  icon: LineIcon(_q.repeat == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded),
                  onPressed: () => _np.setQueue(_q.cycleRepeat()),
                ),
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
    _np.setQueue(PlayQueue(files, 0, repeat: _q.repeat).withShuffle(_q.shuffle), reload: true);
  }

  /// Fila editável: tocar, arrastar para reordenar, deslizar para remover, salvar como playlist.
  void _showQueue() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        void edit(PlayQueue next) {
          final changedCurrent = next.current != _current;
          _np.setQueue(next, reload: changedCurrent);
          setSheet(() {});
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
                  icon: const LineIcon(Icons.playlist_add_rounded),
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
                      child: const LineIcon(Icons.delete_rounded),
                    ),
                    child: ListTile(
                      leading: LineIcon(i == _index ? Icons.equalizer_rounded : Icons.music_note_rounded),
                      title: Text(baseName(_queue[i]), maxLines: 1, overflow: TextOverflow.ellipsis),
                      selected: i == _index,
                      onTap: () {
                        Navigator.pop(ctx);
                        if (i != _index) _np.load(i);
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
