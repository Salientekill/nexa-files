import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show max;

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:fvp/fvp.dart';
import 'package:fvp/mdk.dart' as fvp;
import 'package:video_player/video_player.dart';

import '../../core/app_state.dart';
import '../../core/audio_filter.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/perf_log.dart';
import '../../core/notifications.dart';
import '../../core/platform_bridge.dart';
import '../../core/resume_store.dart';
import '../../core/thumbs.dart';
import '../../l10n/l10n.dart';
import '../editors/video_editor_page.dart';
import '../media/media_menu.dart';
import '../network/cast_page.dart';
import '../vault/vault_open.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import 'now_playing.dart';
import 'player_menu.dart';
import 'subtitle_files.dart';
import 'subtitle_style.dart';
import 'video_controls.dart';
import 'video_tracks.dart';
import '../widgets/line_icon.dart';

enum _Drag { none, seek, brightness, volume, pan }

/// Player de vídeo no estilo MX Player: gestos (arrastar = avançar/brilho/volume, toque duplo ±N s,
/// pinça = zoom), velocidade, travar, modos de tela, legendas .srt/.vtt, retomar, playlist da pasta
/// e janela flutuante. [path] pode ser um arquivo ou um link http(s) (stream: MP4, HLS .m3u8, DASH, rádio).
class VideoPage extends StatefulWidget {
  const VideoPage({super.key, required this.path, this.queue});
  final String path;

  /// Vídeos escolhidos para tocar em sequência; sem ela, a fila é a pasta do vídeo.
  final List<String>? queue;

  bool get isStream => path.startsWith('http://') || path.startsWith('https://');

  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> {
  List<String> _queue = const [];
  int _index = 0;
  VideoPlayerController? _ctrl;
  (bool, int, int)? _sentMedia; // último estado mandado à MediaSession (só com segundo plano ligado)
  // Legendas: arquivo .srt/.vtt ao lado ou faixa embutida (MKV/MP4); áudio: faixa escolhida.
  bool _hasExternalSubs = false;
  String? _externalSubName;
  List<Caption> _externalSubs = const []; // para mandar junto à TV
  MediaTracks _tracks = const MediaTracks();
  int _audioTrack = 0, _subtitle = subtitleOff;
  String _embeddedText = '';
  double _embeddedEnd = 0;
  bool _controls = true, _locked = false, _wasPlaying = false, _ended = false, _landscape = true;
  bool _pip = false;
  Timer? _hideTimer, _feedbackTimer;
  bool _panelOpen = false; // com o painel de opções aberto, os controles não somem sozinhos
  String? _feedback, _error;
  VideoFit _fit = VideoFit.fit;
  double _speed = AppState.instance.settings.defaultSpeed, _zoom = 1, _zoomStart = 1;
  // Menu "Mais" (MX Player): atrasos, equalizador/reforço, cores, timer, repetição, decodificador.
  Duration _subDelay = Duration.zero, _audioDelay = Duration.zero;
  int _eq = 0;
  double _boost = 1;
  (double, double, double) _colors = (0, 0, 0);
  Timer? _sleepTimer;
  bool _sleepAtEnd = false, _loop = false;
  bool _software = _hwStuck || !AppState.instance.settings.hwDecoder;
  bool _background = AppState.instance.settings.playInBackground;
  Duration? _a, _b; // repetição A-B

  // Gesto de arrastar em andamento.
  Offset _dragStart = Offset.zero;
  Offset _pan = Offset.zero, _panStart = Offset.zero; // deslocamento da imagem com zoom
  double? _speedHeld; // velocidade de antes de segurar o dedo (2×)
  _Drag _drag = _Drag.none;
  Duration _seekFrom = Duration.zero, _seekTo = Duration.zero;
  double _bright = .5, _brightStart = .5;
  int _vol = 0, _volMax = 15, _volStart = 0;

  String get _current => _queue.isEmpty ? widget.path : _queue[_index];

  String get _title {
    if (!widget.isStream) return baseName(_current);
    final u = Uri.tryParse(_current);
    final last = u?.pathSegments.where((s) => s.isNotEmpty).lastOrNull;
    if (last != null && u!.host == '127.0.0.1') return last; // da nuvem ou de um servidor, pelo próprio app
    return last == null ? (u?.host ?? _current) : '${u!.host} · $last';
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    pipMode.addListener(_onPip);
    audioNoisy.addListener(_onNoisy);
    NowPlaying.instance.cover(true, pause: true);
    if (!AppState.instance.settings.openLandscape) _setLandscape(false);
    final picked = widget.queue;
    _queue = picked != null && picked.contains(widget.path) ? picked : [widget.path];
    _index = _queue.indexOf(widget.path);
    _load(_index);
    if (!widget.isStream && picked == null) _loadQueue();
    screenBrightness().then((b) => _bright = b);
    mediaVolume().then((v) {
      _vol = v.$1;
      _volMax = v.$2;
    });
  }

  void _loadQueue() {
    siblingsOfKind(widget.path).then((list) {
      if (!mounted) return;
      setState(() {
        _queue = list;
        _index = list.indexOf(widget.path);
      });
    });
  }

  /// Segundo plano ligado: mesma MediaSession da música (tela de bloqueio, notificação, fone).
  void _syncMedia(VideoPlayerValue v) {
    if (!_background) {
      if (_sentMedia != null) _stopMedia();
      return;
    }
    if (!v.isInitialized) return;
    final key = (v.isPlaying, _index, v.duration.inMilliseconds);
    if (key == _sentMedia) return; // o sistema extrapola a posição; só manda quando algo muda
    if (_sentMedia == null) Notifications.setMediaHandler(_onMediaCommand);
    _sentMedia = key;
    // Do cofre: a tela de bloqueio é pública, então o nome do vídeo não aparece nela.
    final private = VaultOpen.contains(_current);
    Notifications.media(
      title: private ? context.l10n.vaultTitle : _title,
      artist: !private && _queue.length > 1 ? context.l10n.viewerVideoOf(_index + 1, _queue.length) : 'Nexa Files',
      playing: v.isPlaying,
      duration: v.duration,
      position: v.position,
    );
  }

  void _stopMedia() {
    _sentMedia = null;
    Notifications.setMediaHandler(null);
    Notifications.mediaStop();
  }

  void _onMediaCommand(String cmd, int? positionMs) {
    final c = _ctrl;
    if (!mounted || c == null) return;
    switch (cmd) {
      case 'play':
        c.play();
      case 'pause' || 'stop':
        c.pause();
      case 'next':
        if (_index + 1 < _queue.length) unawaited(_load(_index + 1));
      case 'previous':
        if (_index > 0) unawaited(_load(_index - 1));
      case 'seek':
        c.seekTo(Duration(milliseconds: positionMs ?? 0));
        _sentMedia = null;
    }
  }

  @override
  void dispose() {
    PerfLog.instance.dev('player: fechando ${baseName(_current)}');
    if (_sentMedia != null) _stopMedia();
    NowPlaying.instance.cover(false);
    _saveResume();
    pipMode.removeListener(_onPip);
    audioNoisy.removeListener(_onNoisy);
    _hideTimer?.cancel();
    _feedbackTimer?.cancel();
    _sleepTimer?.cancel();
    unawaited(_release(_ctrl));
    keepScreenOn(false);
    setAutoPip(false);
    setScreenBrightness(-1); // devolve o brilho do sistema
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  // Com a PR #413 do fvp (packages/fvp), um MediaCodec empacado não trava mais o app, mas aquele
  // player nunca termina de ser liberado. Daí em diante a sessão usa o decodificador por software.
  static bool _hwStuck = false;

  static Future<void> _release(VideoPlayerController? c) async {
    if (c == null) return;
    await c.dispose().timeout(
      const Duration(seconds: 3),
      onTimeout: () {
        _hwStuck = true;
        PerfLog.instance.log('player: liberação não terminou em 3 s; software até reiniciar o app');
      },
    );
  }

  void _onPip() => setState(() => _pip = pipMode.value);

  void _onNoisy() {
    if (AppState.instance.settings.pauseOnNoisy) _ctrl?.pause();
  }

  void _saveResume() {
    final v = _ctrl?.value;
    // Vídeo do cofre: o nome decifrado não pode ir para o JSON de posições, que não é cifrado.
    if (v == null || !v.isInitialized || VaultOpen.contains(_current)) return;
    ResumeStore.save(_current, v.position, v.duration);
  }

  /// A legenda importada antes neste vídeo ou a que tem o mesmo nome dele (filme.srt, .vtt, .ass, .ssa, .smi).
  Future<ClosedCaptionFile?> _subtitleFor(String path) async {
    if (await SubtitleStore.get(path) case (final file, final name)?) {
      try {
        final captions = await _captionFile(file);
        _externalSubName = name;
        return captions;
      } on Object {
        // estragou depois de importada: segue com a do lado do vídeo
      }
    }
    final dot = path.lastIndexOf('.');
    final stem = dot > 0 ? path.substring(0, dot) : path;
    for (final ext in [
      for (final e in subtitleExts) ...[e, e.toUpperCase()],
    ]) {
      final f = File('$stem.$ext');
      if (!f.existsSync()) continue;
      _externalSubName = baseName(f.path);
      return _captionFile(f);
    }
    return null;
  }

  Future<ClosedCaptionFile> _captionFile(File f) => f.readAsBytes().then((bytes) {
    // Muitas legendas brasileiras antigas são Latin-1, não UTF-8.
    final text = utf8.decode(bytes, allowMalformed: true);
    final fixed = text.contains('�') ? latin1.decode(bytes) : text;
    return switch (extensionOf(f.path)) {
      'vtt' => WebVTTCaptionFile(fixed),
      'ass' || 'ssa' => AssCaptionFile(fixed),
      'smi' || 'sami' => SmiCaptionFile(fixed),
      _ => SubRipCaptionFile(fixed),
    };
  });

  /// "Importar legenda…": .srt/.vtt/.ass/.smi de qualquer pasta, aplicada sem reabrir o vídeo.
  Future<void> _importSubtitle(VideoPlayerController c) async {
    final picked = await pickFilesInFolders(
      context,
      title: context.l10n.viewerImportSubtitle,
      accept: (p) => subtitleExts.contains(extensionOf(p)),
      start: parentOf(_current),
    );
    final path = picked?.firstOrNull;
    if (path == null || !mounted || !identical(c, _ctrl)) return;
    final ClosedCaptionFile captions;
    try {
      captions = await _captionFile(File(path));
    } on Object catch (e) {
      debugPrint('legenda: $e');
      if (mounted) showSnack(context, context.l10n.timelineOpenFailed(baseName(path)));
      return;
    }
    final video = _current;
    await c.setClosedCaptionFile(Future.value(captions));
    // Do cofre: o nome do vídeo e a legenda não podem ficar guardados fora dele.
    if (!VaultOpen.contains(video)) {
      await SubtitleStore.save(video, path);
      await TrackStore.save(video, _audioTrack, subtitleExternal);
    }
    if (!mounted || !identical(c, _ctrl)) return;
    setState(() {
      _externalSubName = baseName(path);
      _hasExternalSubs = true;
      _externalSubs = captions.captions;
      _subtitle = subtitleExternal;
    });
    if (_tracks.subtitles.isNotEmpty) c.setSubtitleTracks(const []);
  }

  int _loading = 0;

  Future<void> _load(int i, {Duration? at}) async {
    final load = ++_loading;
    _saveResume();
    final old = _ctrl;
    final path = _queue[i];
    // Do cofre: o nome decifrado não vai para video_seen.json, que não é cifrado.
    if (!widget.isStream && !VaultOpen.contains(path)) unawaited(VideoSeen.markSeen(path));
    final subs = widget.isStream ? null : await _subtitleFor(path).catchError((_) => null);
    if (!mounted || load != _loading) return; // trocou de vídeo enquanto a legenda abria
    final c = widget.isStream
        ? VideoPlayerController.networkUrl(
            Uri.parse(path),
            videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: _background),
          )
        : VideoPlayerController.file(
            File(path),
            closedCaptionFile: subs == null ? null : Future.value(subs),
            videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: _background),
          );
    // A fila da pasta pode ter chegado durante a espera, com este vídeo em outra posição.
    final now = _queue.indexOf(path);
    setState(() {
      _index = now < 0 ? i : now;
      _ctrl = c;
      _hasExternalSubs = subs != null;
      _externalSubs = subs?.captions ?? const [];
      _tracks = const MediaTracks();
      _embeddedText = '';
      _ended = false;
      _error = null;
      _zoom = 1;
      _pan = Offset.zero;
    });
    final dev = PerfLog.instance.dev;
    dev('player: abrindo ${baseName(path)} (${_software ? 'software' : 'hardware'})');
    await _release(old);
    c.addListener(() => _onTick(c));
    try {
      await c.initialize();
    } on Object catch (e) {
      dev('player: falha ao abrir: $e');
      if (mounted && identical(c, _ctrl)) {
        // Sem isso a tela de bloqueio continua mostrando o vídeo anterior.
        if (_sentMedia != null) _stopMedia();
        setState(
          () => _error = widget.isStream ? context.l10n.viewerStreamError : context.l10n.viewerUnsupportedFormat,
        );
      }
      return;
    }
    if (!mounted || !identical(c, _ctrl)) return;
    await _readTracks(c);
    if (!mounted || !identical(c, _ctrl)) return;
    final size = c.value.size;
    dev(
      'player: aberto ${size.width.toInt()}×${size.height.toInt()}, ${c.value.duration}, '
      'áudio ${_tracks.audio.length}, legendas ${_tracks.subtitles.length}',
    );
    if (AppState.instance.settings.openLandscape) _setLandscape(size.width >= size.height);
    await c.setPlaybackSpeed(_speed);
    _applyTuning(c);
    final resume = at == null && AppState.instance.settings.resumePlayback ? await ResumeStore.get(path) : null;
    if (at != null) await c.seekTo(at);
    if (resume != null && resume < c.value.duration) {
      dev('player: retomando em $resume');
      await c.seekTo(resume);
      if (mounted) _offerRestart(resume);
    } else if (at == null && _software) {
      await c.seekTo(Duration.zero); // reabre o fluxo já com o decodificador por software
    }
    await c.play();
    _scheduleHide();
  }

  /// Lê as faixas do arquivo (fvp) e escolhe áudio/legenda em português quando houver.
  Future<void> _readTracks(VideoPlayerController c) async {
    MediaTracks tracks;
    try {
      tracks = MediaTracks.of(c.getMediaInfo());
    } on Object {
      tracks = const MediaTracks(); // player sem suporte a faixas: segue só com o arquivo .srt
    }
    c.onSubtitleText((start, end, text) {
      if (!mounted || !identical(c, _ctrl)) return;
      setState(() {
        _embeddedText = text.map(cleanSubtitleLine).where((l) => l.isNotEmpty).join('\n');
        _embeddedEnd = end;
      });
    });
    _tracks = tracks;
    // A escolha feita à mão neste vídeo vale mais que a regra do português.
    final saved = tracks.saved(await TrackStore.get(_current), hasExternal: _hasExternalSubs);
    if (!mounted || !identical(c, _ctrl)) return;
    if (saved != null) return _applyTracks(c, saved.$1, saved.$2);
    final audio = tracks.audio.length > 1 ? MediaTracks.preferred(tracks.audio) : 0;
    final subtitle = _hasExternalSubs
        ? subtitleExternal
        : tracks.subtitles.isNotEmpty
        ? MediaTracks.preferred(tracks.subtitles)
        : subtitleOff;
    _applyTracks(c, audio, subtitle);
  }

  void _applyTracks(VideoPlayerController c, int audio, int subtitle) {
    if (_tracks.audio.length > 1) c.setAudioTracks([audio]);
    if (_tracks.subtitles.isNotEmpty) {
      c.setSubtitleTracks(subtitle >= 0 ? [subtitle] : const []);
      // O player já leu adiante sem a faixa nova: reposiciona para reler e não perder a fala atual.
      if (subtitle >= 0) c.seekTo(c.value.position);
    }
    setState(() {
      _audioTrack = audio;
      _subtitle = subtitle;
      _embeddedText = '';
    });
  }

  Future<void> _openTracks() async {
    final c = _ctrl;
    if (c == null) return;
    final choice = await showTracksSheet(
      context,
      tracks: _tracks,
      audio: _audioTrack,
      subtitle: _subtitle,
      externalName: _hasExternalSubs ? _externalSubName : null,
    );
    if (choice == null || !mounted || !identical(c, _ctrl)) return;
    if (choice.$2 == subtitleImport) return _importSubtitle(c);
    _applyTracks(c, choice.$1, choice.$2);
    if (!VaultOpen.contains(_current)) unawaited(TrackStore.save(_current, choice.$1, choice.$2)); // idem
  }

  String _captionText(VideoPlayerValue v) => switch (_subtitle) {
    subtitleExternal => v.caption.text,
    subtitleOff => '',
    _ => _embeddedText,
  };

  void _offerRestart(Duration from) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(context.l10n.viewerResumingFrom(formatClock(from))),
          action: SnackBarAction(label: context.l10n.viewerFromStart, onPressed: () => _ctrl?.seekTo(Duration.zero)),
        ),
      );
  }

  void _onTick(VideoPlayerController c) {
    if (!mounted || !identical(c, _ctrl)) return;
    final v = c.value;
    _syncMedia(v);
    if (v.isPlaying != _wasPlaying) {
      _wasPlaying = v.isPlaying;
      keepScreenOn(v.isPlaying); // tela não apaga só enquanto toca
      final size = v.size;
      setAutoPip(v.isPlaying && !_background, w: size.width.round(), h: size.height.round());
    }
    // A faixa embutida avisa quando um texto começa; some sozinho ao passar do fim dele.
    if (_embeddedText.isNotEmpty && v.position.inMilliseconds / 1000 > _embeddedEnd) _embeddedText = '';
    final finished = v.isInitialized && !v.isPlaying && v.duration > Duration.zero && v.position >= v.duration;
    if (finished && !_ended) {
      _ended = true;
      // Assistido até o fim: esquece a posição (o cofre nunca entra no arquivo).
      if (!VaultOpen.contains(_current)) ResumeStore.save(_current, v.duration, v.duration);
      if (_sleepAtEnd) {
        _sleepAtEnd = false;
        _show(context.l10n.viewerTimerEndReached);
      } else {
        switch (AppState.instance.settings.videoEnd) {
          case VideoEndAction.next when _index < _queue.length - 1:
            return unawaited(_load(_index + 1));
          case VideoEndAction.close:
            return unawaited(Navigator.of(context).maybePop());
          case VideoEndAction.repeat:
            _ended = false;
            unawaited(c.seekTo(Duration.zero).then((_) => c.play()));
            return;
          case VideoEndAction.next || VideoEndAction.stop:
            break;
        }
      }
      setState(() => _controls = true);
    }
    setState(() {});
  }

  void _setLandscape(bool on) {
    _landscape = on;
    SystemChrome.setPreferredOrientations(
      on
          ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : const [DeviceOrientation.portraitUp],
    );
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    // Com leitor de tela os controles não somem sozinhos: sumiriam com o foco em cima, e tocar no vídeo para
    // trazê-los de volta é um gesto que quem não vê a tela não tem como mirar.
    if (!mounted || MediaQuery.accessibleNavigationOf(context)) return;
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && !_panelOpen && (_ctrl?.value.isPlaying ?? false)) setState(() => _controls = false);
    });
  }

  void _show(String text) {
    _feedbackTimer?.cancel();
    setState(() => _feedback = text);
    // "10 s »" de um gesto lê-se num relance; "Quadro salvo" ou "A-B: 01:02 – 03:04" precisam de mais tempo.
    final ms = (700 + 45 * (text.length - 8)).clamp(700, 2500);
    _feedbackTimer = Timer(Duration(milliseconds: ms), () {
      if (mounted) setState(() => _feedback = null);
    });
  }

  void _togglePlay() {
    final c = _ctrl;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      c.pause();
    } else {
      if (_ended) c.seekTo(Duration.zero);
      _ended = false;
      c.play();
    }
    _scheduleHide();
  }

  void _seekBy(Duration d) {
    final c = _ctrl;
    if (c == null) return;
    final target = c.value.position + d;
    c.seekTo(target < Duration.zero ? Duration.zero : target);
    _show(d.isNegative ? '« ${d.inSeconds.abs()} s' : '${d.inSeconds} s »');
  }

  // ---- Gestos ----

  void _onDoubleTap(Offset at) {
    if (_locked) return;
    final w = MediaQuery.sizeOf(context).width;
    final step = Duration(seconds: AppState.instance.settings.doubleTapSeek);
    if (at.dx < w / 3) {
      _seekBy(-step);
    } else if (at.dx > w * 2 / 3) {
      _seekBy(step);
    } else {
      _togglePlay();
    }
  }

  void _onScaleStart(ScaleStartDetails d) {
    if (_locked) return;
    _dragStart = d.localFocalPoint;
    _drag = _Drag.none;
    _zoomStart = _zoom;
    _panStart = _pan;
  }

  /// Com zoom, a imagem não pode sair da tela: limita o deslocamento à sobra de cada lado.
  Offset _clampPan(Offset o) {
    final size = MediaQuery.sizeOf(context);
    final mx = size.width * (_zoom - 1) / 2, my = size.height * (_zoom - 1) / 2;
    return Offset(o.dx.clamp(-mx, mx), o.dy.clamp(-my, my));
  }

  // Segurar o dedo: 2× enquanto estiver pressionado, como no MX Player.
  void _onLongPressStart(LongPressStartDetails d) {
    final c = _ctrl;
    if (_locked || c == null || !c.value.isPlaying || _speedHeld != null) return;
    _speedHeld = _speed;
    c.setPlaybackSpeed(2);
    _feedbackTimer?.cancel();
    setState(() => _feedback = '2× ▸▸');
  }

  void _onLongPressEnd(LongPressEndDetails d) {
    final before = _speedHeld;
    if (before == null) return;
    _speedHeld = null;
    _ctrl?.setPlaybackSpeed(before);
    setState(() => _feedback = null);
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (_locked) return;
    if (d.pointerCount >= 2) {
      setState(() {
        _zoom = (_zoomStart * d.scale).clamp(1.0, 4.0);
        _pan = _clampPan(_pan);
      });
      return _show(context.l10n.viewerZoomPercent((_zoom * 100).round()));
    }
    final size = MediaQuery.sizeOf(context);
    final delta = d.localFocalPoint - _dragStart;
    if (_drag == _Drag.none) {
      if (delta.distance < 24) return;
      if (_zoom > 1) {
        _drag = _Drag.pan; // com zoom, um dedo arrasta a imagem
      } else if (delta.dx.abs() > delta.dy.abs()) {
        _drag = _Drag.seek;
        _seekFrom = _ctrl?.value.position ?? Duration.zero;
      } else if (!AppState.instance.settings.playerGestures) {
        return; // brilho/volume desligados: arrastar na vertical não faz nada
      } else if (_dragStart.dx < size.width / 2) {
        _drag = _Drag.brightness;
        _brightStart = _bright;
      } else {
        _drag = _Drag.volume;
        _volStart = _vol;
      }
    }
    final vertical = -delta.dy / (size.height * .7); // subir = aumentar
    switch (_drag) {
      case _Drag.seek:
        // Largura da tela inteira = 2 minutos, como no MX Player.
        final total = _ctrl?.value.duration ?? Duration.zero;
        var to = _seekFrom + Duration(milliseconds: (delta.dx / size.width * 120000).round());
        if (to < Duration.zero) to = Duration.zero;
        if (to > total) to = total;
        _seekTo = to;
        final diff = to - _seekFrom;
        _show('${diff.isNegative ? '-' : '+'}${formatClock(diff.abs())}\n${formatClock(to)}');
      case _Drag.brightness:
        _bright = (_brightStart + vertical).clamp(.01, 1.0);
        setScreenBrightness(_bright);
        _show(context.l10n.viewerBrightnessPercent((_bright * 100).round()));
      case _Drag.volume:
        final v = (_volStart + vertical * _volMax).round().clamp(0, _volMax);
        if (v != _vol) setMediaVolume(_vol = v);
        _show(context.l10n.viewerVolumeLevel(_vol, _volMax));
      case _Drag.pan:
        setState(() => _pan = _clampPan(_panStart + delta));
      case _Drag.none:
        break;
    }
  }

  void _onScaleEnd(ScaleEndDetails d) {
    if (_drag == _Drag.seek) _ctrl?.seekTo(_seekTo);
    _drag = _Drag.none;
  }

  Future<void> _enterPip() async {
    final size = _ctrl?.value.size ?? const Size(16, 9);
    if (!await enterPip(size.width.round(), size.height.round()) && mounted) {
      _show(context.l10n.viewerPipUnavailable);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _ctrl!;
    final v = c.value;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() => _controls = !_controls);
              if (_controls) _scheduleHide();
            },
            onDoubleTapDown: (d) => _onDoubleTap(d.localPosition),
            onDoubleTap: () {},
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: _onScaleEnd,
            onLongPressStart: _onLongPressStart,
            onLongPressEnd: _onLongPressEnd,
            child: ClipRect(child: _video(v, c)),
          ),
          if (_captionText(v).isNotEmpty)
            Positioned(
              left: 24,
              right: 24,
              // Até 70% da tela para cima; com os controles à vista, nunca atrás deles.
              bottom: max(
                _controls && !_pip ? 96 : 24,
                24 + AppState.instance.settings.subtitleLift * MediaQuery.sizeOf(context).height * .7,
              ),
              child: _caption(_captionText(v)),
            ),
          if (_feedback != null && !_pip)
            Align(
              alignment: const Alignment(0, -.45), // acima do botão de play
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(16)),
                // liveRegion: o leitor de tela anuncia o aviso (timer, trava, quadro salvo) sem precisar do foco.
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _feedback!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          if (!_pip && _controls) _locked ? _lockedOverlay() : _controlsOverlay(v),
        ],
      ),
    );
  }

  Widget _video(VideoPlayerValue v, VideoPlayerController c) {
    if (_error != null) {
      return Center(
        child: Text(_error!, style: const TextStyle(color: Colors.white)),
      );
    }
    if (!v.isInitialized) return const Center(child: CircularProgressIndicator());
    Widget picture = SizedBox.expand(
      child: FittedBox(
        fit: _fit.box,
        child: SizedBox(width: v.size.width, height: v.size.height, child: VideoPlayer(c)),
      ),
    );
    final ratio = _fit.ratio;
    if (ratio != null) {
      picture = Center(
        child: AspectRatio(aspectRatio: ratio, child: picture),
      );
    }
    return Transform.translate(
      offset: _pan,
      child: Transform.scale(scale: _zoom, child: picture),
    );
  }

  Widget _lockedOverlay() => SafeArea(
    child: Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: IconButton.filled(
          style: IconButton.styleFrom(backgroundColor: Colors.white24),
          tooltip: context.l10n.viewerUnlock,
          icon: const LineIcon(Icons.lock_rounded, color: Colors.white),
          onPressed: () {
            setState(() => _locked = false);
            _scheduleHide();
          },
        ),
      ),
    ),
  );

  Widget _controlsOverlay(VideoPlayerValue v) => VideoControls(
    title: _title,
    value: v,
    speed: _speed,
    fit: _fit,
    hasSubtitles: !widget.isStream || _tracks.subtitles.isNotEmpty || _tracks.audio.length > 1, // local: importar
    subtitlesOn: _subtitle != subtitleOff,
    hasPrevious: _index > 0,
    hasNext: _index < _queue.length - 1,
    onPlayPause: _togglePlay,
    previewFrame: widget.isStream ? null : (at) => videoFrameAt(_current, at),
    onPanel: (open) {
      _panelOpen = open;
      if (!open) _scheduleHide();
    },
    onSeek: (d) {
      _ctrl?.seekTo(d);
      _scheduleHide();
    },
    onPrevious: () => _load(_index - 1),
    onNext: () => _load(_index + 1),
    onSpeed: (s) {
      setState(() => _speed = s);
      _ctrl?.setPlaybackSpeed(s);
      _scheduleHide();
    },
    onFit: () {
      setState(() {
        _fit = _fit.next;
        _zoom = 1;
        _pan = Offset.zero;
      });
      _show(_fit.label(context.l10n));
      _scheduleHide();
    },
    onSubtitles: _openTracks,
    onRotate: () => _setLandscape(!_landscape),
    onPip: _enterPip,
    onLock: () {
      setState(() => _locked = true);
      _show(context.l10n.viewerControlsLocked);
    },
    onEdit: widget.isStream ? null : _edit,
    onMore: _more,
  );

  Widget _caption(String text) {
    final s = AppState.instance.settings;
    return Center(
      child: SubtitleText(text, settings: s, base: _pip ? 11 : 18),
    );
  }

  // ---- Menu "Mais" ----

  /// Reaplica os ajustes da sessão (também no controlador novo ao trocar de vídeo na playlist).
  void _applyTuning(VideoPlayerController c) {
    try {
      c.setProperty('subtitle.delay', (_subDelay.inMilliseconds / 1000).toString());
      c.setProperty(
        'audio.avfilter',
        audioFilterGraph(gains: eqPresets[_eq].gains, boost: _boost, delayMs: _audioDelay.inMilliseconds),
      );
      final (br, co, sa) = _colors;
      c.setBrightness(br);
      c.setContrast(co);
      c.setSaturation(sa);
      if (Platform.isAndroid) {
        c.setVideoDecoders(_software ? const ['FFmpeg', 'dav1d'] : const ['AMediaCodec', 'FFmpeg', 'dav1d']);
      }
    } on Object {
      // Sem fvp os ajustes simplesmente não se aplicam.
    }
    // Legenda externa (.srt) é desenhada pelo Flutter: offset negativo = mostrar mais tarde.
    c.setCaptionOffset(-_subDelay);
    c.setLooping(_loop || _a != null);
    if (_a != null) c.setRange(from: _a!.inMilliseconds, to: _b?.inMilliseconds ?? -1);
  }

  Future<void> _more() async {
    final c = _ctrl;
    if (c == null || !c.value.isInitialized) return;
    _hideTimer?.cancel();
    final l = context.l10n;
    final sleeping = _sleepAtEnd || (_sleepTimer?.isActive ?? false);
    final pick = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        Widget item(String id, IconData icon, String title, [String? sub]) => ListTile(
          leading: LineIcon(icon),
          title: Text(title),
          subtitle: sub == null ? null : Text(sub),
          onTap: () => Navigator.pop(ctx, id),
        );
        final ab = _a == null
            ? l.viewerAbMarkA
            : _b == null
            ? l.viewerAbMarkB
            : l.viewerAbStop;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_queue.length > 1)
                  item('queue', Icons.playlist_play_rounded, l.viewerQueue, l.viewerVideoOf(_index + 1, _queue.length)),
                item('subdelay', Icons.subtitles_rounded, l.viewerSyncSubtitle, formatDelay(_subDelay)),
                item('substyle', Icons.format_size_rounded, l.viewerSubtitleStyle),
                item('audiodelay', Icons.graphic_eq_rounded, l.viewerSyncAudio, formatDelay(_audioDelay)),
                item(
                  'audio',
                  Icons.equalizer_rounded,
                  l.viewerEqAndVolume,
                  '${eqPresets[_eq].name} · ${(_boost * 100).round()}%',
                ),
                item('colors', Icons.tune_rounded, l.viewerVideoColors),
                item(
                  'sleep',
                  Icons.bedtime_rounded,
                  l.viewerSleepTimer,
                  _sleepAtEnd ? l.viewerSleepAtEnd : (sleeping ? l.viewerActive : l.viewerOff),
                ),
                item('loop', Icons.repeat_one_rounded, _loop ? l.viewerLoopOn : l.viewerLoop),
                item(
                  'ab',
                  Icons.repeat_rounded,
                  ab,
                  _a == null ? null : '${formatClock(_a!)}${_b == null ? '' : ' → ${formatClock(_b!)}'}',
                ),
                if (!widget.isStream) item('cast', Icons.cast_rounded, l.viewerCast, 'DLNA: Samsung, LG, Sony…'),
                item('info', Icons.info_outline_rounded, l.viewerMediaInfo),
                item('shot', Icons.photo_camera_rounded, l.viewerSnapshot, l.viewerSnapshotHint),
                item('frame', Icons.skip_next_rounded, l.viewerFrameStep),
                item(
                  'bg',
                  Icons.headphones_rounded,
                  _background ? l.viewerBackgroundOn : l.viewerBackground,
                  l.viewerBackgroundHint,
                ),
                if (Platform.isAndroid)
                  item(
                    'decoder',
                    Icons.memory_rounded,
                    _software ? l.viewerDecoderSw : l.viewerDecoderHw,
                    l.viewerDecoderHint,
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || pick == null || !identical(c, _ctrl)) return;
    switch (pick) {
      case 'queue':
        final i = await showModalBottomSheet<int>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (ctx) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .8),
              child: ListView.builder(
                shrinkWrap: true,
                controller: ScrollController(initialScrollOffset: (_index * 56.0 - 112).clamp(0, double.infinity)),
                itemCount: _queue.length,
                itemBuilder: (_, i) => ListTile(
                  leading: LineIcon(i == _index ? Icons.play_arrow_rounded : Icons.movie_outlined),
                  title: Text(baseName(_queue[i]), maxLines: 1, overflow: TextOverflow.ellipsis),
                  selected: i == _index,
                  onTap: () => Navigator.pop(ctx, i),
                ),
              ),
            ),
          ),
        );
        if (i != null && i != _index && mounted && identical(c, _ctrl)) await _load(i);
      case 'subdelay':
        await showDelayDialog(
          context,
          title: l.viewerSyncSubtitle,
          hint: l.viewerSubDelayHint,
          initial: _subDelay,
          onChange: (d) {
            _subDelay = d;
            _applyTuning(c);
          },
        );
      case 'substyle':
        await showSubtitleStyleSheet(context);
      case 'audiodelay':
        await showDelayDialog(
          context,
          title: l.viewerSyncAudio,
          hint: l.viewerAudioDelayHint,
          initial: _audioDelay,
          allowNegative: false,
          onChange: (d) {
            _audioDelay = d;
            _applyTuning(c);
          },
        );
      case 'audio':
        await showAudioSheet(
          context,
          preset: _eq,
          boost: _boost,
          onChange: (p, b) {
            _eq = p;
            _boost = b;
            _applyTuning(c);
          },
        );
      case 'colors':
        await showColorSheet(
          context,
          initial: _colors,
          onChange: (b, co, sa) {
            _colors = (b, co, sa);
            _applyTuning(c);
          },
        );
      case 'sleep':
        final m = await pickSleepTimer(context, active: sleeping);
        if (m == null) break;
        _sleepTimer?.cancel();
        _sleepAtEnd = m == -1;
        if (m > 0) {
          _sleepTimer = Timer(Duration(minutes: m), () {
            _ctrl?.pause();
            if (mounted) _show(l.viewerTimerPaused);
          });
        }
        _show(switch (m) {
          0 => l.viewerTimerOff,
          -1 => l.viewerStopAtEnd,
          _ => l.viewerStopInMinutes(m),
        });
      case 'loop':
        _loop = !_loop;
        _applyTuning(c);
        _show(_loop ? l.viewerLooping : l.viewerLoopOff);
      case 'ab':
        _markAB(c);
      case 'cast':
        await c.pause();
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CastPage(
              path: _current,
              startAt: c.value.position,
              subtitle: _subtitle == subtitleExternal && _externalSubs.isNotEmpty
                  ? (name: _externalSubName ?? '', srt: toSrt(_externalSubs, delay: _subDelay))
                  : null,
            ),
          ),
        );
      case 'info':
        fvp.MediaInfo? info;
        try {
          info = c.getMediaInfo();
        } on Object {
          info = null; // sem fvp: mostra só o nome
        }
        await showMediaInfoSheet(context, info, _title);
      case 'shot':
        await _snapshot(c);
      case 'frame':
        await c.pause();
        await c.step(frames: 1);
      case 'bg':
        // A opção só vale ao criar o player: recria no mesmo ponto.
        _background = !_background;
        if (_background) setAutoPip(false);
        await _load(_index, at: c.value.position);
        _show(_background ? l.viewerBgPlays : l.viewerBgPauses);
      case 'decoder':
        _software = !_software;
        _applyTuning(c);
        await c.seekTo(c.value.position); // reabre o fluxo com o decodificador novo
        _show(_software ? l.viewerDecoderSoftware : l.viewerDecoderHardware);
    }
    if (mounted) setState(() {});
    _scheduleHide();
  }

  void _markAB(VideoPlayerController c) {
    final pos = c.value.position;
    if (_a == null) {
      _a = pos;
      _show('A: ${formatClock(pos)}');
    } else if (_b == null && pos > _a!) {
      _b = pos;
      _applyTuning(c);
      c.seekTo(_a!);
      _show(context.l10n.viewerAbRepeating(formatClock(_a!), formatClock(pos)));
    } else {
      _a = _b = null;
      c.setRange(from: 0);
      _applyTuning(c);
      _show(context.l10n.viewerAbOff);
    }
  }

  /// Salva o quadro atual em JPEG (Imagens/Nexa Player).
  Future<void> _snapshot(VideoPlayerController c) async {
    final l = context.l10n;
    final size = c.value.size;
    final w = size.width.round(), h = size.height.round();
    final raw = await c.snapshot(width: w, height: h);
    if (raw == null || raw.length < w * h * 4) return _show(l.viewerSnapshotFailed);
    final frame = img.Image.fromBytes(
      width: w,
      height: h,
      bytes: raw.buffer,
      bytesOffset: raw.offsetInBytes,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
    final dir = joinPath(joinPath(AppState.instance.home, 'Pictures'), 'Nexa Player');
    await Directory(dir).create(recursive: true);
    final stem = baseName(_current).replaceAll(RegExp(r'\.[^.]+$'), '');
    final out = await uniquePath(dir, '${stem}_${formatClock(c.value.position).replaceAll(':', '-')}.jpg');
    await File(out).writeAsBytes(img.encodeJpg(frame, quality: 92));
    await scanMedia([out]);
    _show(l.viewerFrameSaved);
  }

  /// O editor e as ferramentas rápidas: reduzir, dividir, girar e tirar o áudio.
  Future<void> _edit() async {
    await _ctrl?.pause();
    if (!mounted) return;
    final l = context.l10n, path = _current;
    // O que está aberto do cofre é uma cópia que se apaga: só o editor, como antes.
    final tools = VaultOpen.contains(path) ? const <MediaAction>[] : mediaActions(l, path);
    MediaAction? tool;
    if (tools.isNotEmpty) {
      final pick = await showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              if (Platform.isAndroid)
                ListTile(
                  leading: const LineIcon(Icons.movie_edit),
                  title: Text(l.browserEditVideo),
                  onTap: () => Navigator.pop(ctx, -1),
                ),
              for (final (i, a) in tools.indexed)
                ListTile(leading: LineIcon(a.icon), title: Text(a.label), onTap: () => Navigator.pop(ctx, i)),
            ],
          ),
        ),
      );
      if (pick == null || !mounted) return;
      if (pick >= 0) tool = tools[pick];
    }
    // O editor tem a própria interface: libera a rotação e as barras do sistema enquanto ele está aberto.
    await SystemChrome.setPreferredOrientations(const []);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    if (!mounted) return;
    await (tool == null ? editVideoFlow(context, path) : tool.open(context, path));
    if (!mounted) return;
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _setLandscape(_landscape);
  }
}

/// Pede um link (sugere o da área de transferência) e abre no player.
Future<void> openStreamFlow(BuildContext context) async {
  final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim() ?? '';
  if (!context.mounted) return;
  bool valid(String t) {
    final u = Uri.tryParse(t.trim());
    return u != null && (u.isScheme('http') || u.isScheme('https')) && u.host.isNotEmpty;
  }

  final url = await promptText(
    context,
    context.l10n.viewerOpenStreamTitle,
    initial: valid(clip) ? clip : '',
    label: context.l10n.viewerStreamLabel,
    ok: context.l10n.viewerPlayAction,
    validate: (t) => valid(t) ? null : context.l10n.viewerStreamInvalid,
  );
  if (url == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VideoPage(path: url)));
}
