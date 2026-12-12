import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/fs.dart';
import '../../core/platform_bridge.dart';
import '../../core/resume_store.dart';
import '../editors/video_editor_page.dart';
import '../widgets/common.dart';
import 'video_controls.dart';

enum _Drag { none, seek, brightness, volume }

/// Player de vídeo no estilo MX Player: gestos (arrastar = avançar/brilho/volume, toque duplo ±10 s,
/// pinça = zoom), velocidade, travar, modos de tela, legendas .srt/.vtt, retomar, playlist da pasta
/// e janela flutuante. [path] pode ser um arquivo ou um link http(s) (stream: MP4, HLS .m3u8, DASH, rádio).
class VideoPage extends StatefulWidget {
  const VideoPage({super.key, required this.path});
  final String path;

  bool get isStream => path.startsWith('http://') || path.startsWith('https://');

  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> {
  List<String> _queue = const [];
  int _index = 0;
  VideoPlayerController? _ctrl;
  bool _hasSubs = false, _subsOn = true;
  bool _controls = true, _locked = false, _wasPlaying = false, _ended = false, _landscape = true;
  bool _pip = false;
  Timer? _hideTimer, _feedbackTimer;
  String? _feedback, _error;
  VideoFit _fit = VideoFit.fit;
  double _speed = 1, _zoom = 1, _zoomStart = 1;

  // Gesto de arrastar em andamento.
  Offset _dragStart = Offset.zero;
  _Drag _drag = _Drag.none;
  Duration _seekFrom = Duration.zero, _seekTo = Duration.zero;
  double _bright = .5, _brightStart = .5;
  int _vol = 0, _volMax = 15, _volStart = 0;

  String get _current => _queue.isEmpty ? widget.path : _queue[_index];

  String get _title {
    if (!widget.isStream) return baseName(_current);
    final u = Uri.tryParse(_current);
    final last = u?.pathSegments.where((s) => s.isNotEmpty).lastOrNull;
    return last == null ? (u?.host ?? _current) : '${u!.host} • $last';
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    pipMode.addListener(_onPip);
    _queue = [widget.path];
    _load(0);
    if (!widget.isStream) _loadQueue();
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

  @override
  void dispose() {
    _saveResume();
    pipMode.removeListener(_onPip);
    _hideTimer?.cancel();
    _feedbackTimer?.cancel();
    _ctrl?.dispose();
    keepScreenOn(false);
    setAutoPip(false);
    setScreenBrightness(-1); // devolve o brilho do sistema
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _onPip() => setState(() => _pip = pipMode.value);

  void _saveResume() {
    final v = _ctrl?.value;
    if (v != null && v.isInitialized) ResumeStore.save(_current, v.position, v.duration);
  }

  /// Legenda com o mesmo nome do vídeo (filme.srt / filme.vtt), se existir.
  Future<ClosedCaptionFile>? _subtitleFor(String path) {
    final dot = path.lastIndexOf('.');
    final stem = dot > 0 ? path.substring(0, dot) : path;
    for (final ext in ['srt', 'vtt', 'SRT', 'VTT']) {
      final f = File('$stem.$ext');
      if (!f.existsSync()) continue;
      return f.readAsBytes().then((bytes) {
        // Muitas legendas brasileiras antigas são Latin-1, não UTF-8.
        final text = utf8.decode(bytes, allowMalformed: true);
        final fixed = text.contains('�') ? latin1.decode(bytes) : text;
        return ext.toLowerCase() == 'srt' ? SubRipCaptionFile(fixed) : WebVTTCaptionFile(fixed);
      });
    }
    return null;
  }

  Future<void> _load(int i) async {
    _saveResume();
    final old = _ctrl;
    final path = _queue[i];
    final subs = widget.isStream ? null : _subtitleFor(path);
    final c = widget.isStream
        ? VideoPlayerController.networkUrl(Uri.parse(path))
        : VideoPlayerController.file(File(path), closedCaptionFile: subs);
    setState(() {
      _index = i;
      _ctrl = c;
      _hasSubs = subs != null;
      _ended = false;
      _error = null;
      _zoom = 1;
    });
    await old?.dispose();
    c.addListener(() => _onTick(c));
    try {
      await c.initialize();
    } on Object {
      if (mounted && identical(c, _ctrl)) {
        setState(
          () => _error = widget.isStream
              ? 'Não foi possível abrir o stream. Confira o link e a conexão.'
              : 'Formato não suportado pelo player embutido.',
        );
      }
      return;
    }
    if (!mounted || !identical(c, _ctrl)) return;
    final size = c.value.size;
    _setLandscape(size.width >= size.height);
    await c.setPlaybackSpeed(_speed);
    final resume = await ResumeStore.get(path);
    if (resume != null && resume < c.value.duration) {
      await c.seekTo(resume);
      if (mounted) _offerRestart(resume);
    }
    await c.play();
    _scheduleHide();
  }

  void _offerRestart(Duration from) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Continuando de ${formatClock(from)}'),
          action: SnackBarAction(label: 'Do início', onPressed: () => _ctrl?.seekTo(Duration.zero)),
        ),
      );
  }

  void _onTick(VideoPlayerController c) {
    if (!mounted || !identical(c, _ctrl)) return;
    final v = c.value;
    if (v.isPlaying != _wasPlaying) {
      _wasPlaying = v.isPlaying;
      keepScreenOn(v.isPlaying); // tela não apaga só enquanto toca
      final size = v.size;
      setAutoPip(v.isPlaying, w: size.width.round(), h: size.height.round());
    }
    final finished = v.isInitialized && !v.isPlaying && v.duration > Duration.zero && v.position >= v.duration;
    if (finished && !_ended) {
      _ended = true;
      ResumeStore.save(_current, v.duration, v.duration); // assistido até o fim: esquece a posição
      if (_index < _queue.length - 1) return unawaited(_load(_index + 1));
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
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && (_ctrl?.value.isPlaying ?? false)) setState(() => _controls = false);
    });
  }

  void _show(String text) {
    _feedbackTimer?.cancel();
    setState(() => _feedback = text);
    _feedbackTimer = Timer(const Duration(milliseconds: 700), () {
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
    if (at.dx < w / 3) {
      _seekBy(const Duration(seconds: -10));
    } else if (at.dx > w * 2 / 3) {
      _seekBy(const Duration(seconds: 10));
    } else {
      _togglePlay();
    }
  }

  void _onScaleStart(ScaleStartDetails d) {
    if (_locked) return;
    _dragStart = d.localFocalPoint;
    _drag = _Drag.none;
    _zoomStart = _zoom;
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (_locked) return;
    if (d.pointerCount >= 2) {
      setState(() => _zoom = (_zoomStart * d.scale).clamp(1.0, 4.0));
      return _show('Zoom ${(_zoom * 100).round()}%');
    }
    final size = MediaQuery.sizeOf(context);
    final delta = d.localFocalPoint - _dragStart;
    if (_drag == _Drag.none) {
      if (delta.distance < 24) return;
      if (delta.dx.abs() > delta.dy.abs()) {
        _drag = _Drag.seek;
        _seekFrom = _ctrl?.value.position ?? Duration.zero;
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
        _show('Brilho ${(_bright * 100).round()}%');
      case _Drag.volume:
        final v = (_volStart + vertical * _volMax).round().clamp(0, _volMax);
        if (v != _vol) setMediaVolume(_vol = v);
        _show('Volume $_vol/$_volMax');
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
      _show('Janela flutuante indisponível');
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
            child: ClipRect(child: _video(v, c)),
          ),
          if (_hasSubs && _subsOn && v.caption.text.isNotEmpty)
            Positioned(
              left: 24,
              right: 24,
              bottom: _controls && !_pip ? 96 : 24,
              child: Text(
                v.caption.text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: _pip ? 11 : 18,
                  shadows: const [Shadow(blurRadius: 4), Shadow(blurRadius: 8)],
                ),
              ),
            ),
          if (_feedback != null && !_pip)
            Align(
              alignment: const Alignment(0, -.45), // acima do botão de play
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(16)),
                child: Text(
                  _feedback!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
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
    return Transform.scale(
      scale: _zoom,
      child: SizedBox.expand(
        child: FittedBox(
          fit: _fit.box,
          child: SizedBox(width: v.size.width, height: v.size.height, child: VideoPlayer(c)),
        ),
      ),
    );
  }

  Widget _lockedOverlay() => SafeArea(
    child: Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: IconButton.filled(
          style: IconButton.styleFrom(backgroundColor: Colors.white24),
          tooltip: 'Destravar',
          icon: const Icon(Icons.lock_rounded, color: Colors.white),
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
    hasSubtitles: _hasSubs,
    subtitlesOn: _subsOn,
    hasPrevious: _index > 0,
    hasNext: _index < _queue.length - 1,
    onPlayPause: _togglePlay,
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
      });
      _show(_fit.label);
      _scheduleHide();
    },
    onSubtitles: () {
      setState(() => _subsOn = !_subsOn);
      _show(_subsOn ? 'Legendas ligadas' : 'Legendas desligadas');
    },
    onRotate: () => _setLandscape(!_landscape),
    onPip: _enterPip,
    onLock: () {
      setState(() => _locked = true);
      _show('Controles travados');
    },
    onEdit: widget.isStream ? null : _edit,
  );

  Future<void> _edit() async {
    await _ctrl?.pause();
    // O editor tem a própria interface: libera a rotação e as barras do sistema enquanto ele está aberto.
    await SystemChrome.setPreferredOrientations(const []);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    if (!mounted) return;
    await editVideoFlow(context, _current);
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
    'Abrir link de vídeo ou áudio',
    initial: valid(clip) ? clip : '',
    label: 'https://… (MP4, M3U8, rádio)',
    ok: 'Reproduzir',
    validate: (t) => valid(t) ? null : 'Use um link http:// ou https://',
  );
  if (url == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VideoPage(path: url)));
}
