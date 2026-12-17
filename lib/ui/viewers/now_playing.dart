import 'dart:async';
import 'dart:io';

import 'package:fvp/fvp.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/app_state.dart';
import '../../core/audio_filter.dart';
import '../../core/fs.dart';
import '../../core/notifications.dart';
import '../../core/platform_bridge.dart';
import '../../core/play_queue.dart';
import '../../l10n/l10n.dart';

/// Navegador do app, para o mini player abrir a tela do player de qualquer lugar.
final appNavigator = GlobalKey<NavigatorState>();

/// A música que está tocando. Vive fora da tela do player: sair dela não para o som,
/// e o mini player no rodapé continua controlando.
class NowPlaying extends ChangeNotifier {
  NowPlaying._() {
    audioNoisy.addListener(() {
      if (AppState.instance.settings.pauseOnNoisy) ctrl?.pause();
    });
  }
  static final instance = NowPlaying._();

  PlayQueue? queue;
  VideoPlayerController? ctrl;
  bool _ended = false;
  String? error;
  double speed = 1;
  int eq = 0;
  double boost = 1;
  Timer? _sleep;
  bool sleepAtEnd = false;
  (bool, int, int)? _sent; // último estado enviado à MediaSession

  /// Telas que cobrem o mini player (a do próprio player e a de vídeo).
  final covers = ValueNotifier(0);

  bool get active => queue != null && ctrl != null;
  String get current => queue!.current;
  bool get sleeping => sleepAtEnd || (_sleep?.isActive ?? false);

  /// Toca [path]. Sem [list], a fila vira as músicas da mesma pasta. Se já está tocando, só continua.
  void open(String path, {List<String>? list}) {
    if (list == null && active && current == path) return;
    final items = list != null && list.isNotEmpty ? list : [path];
    final q = queue;
    queue = PlayQueue(
      items,
      items.indexOf(path).clamp(0, items.length - 1),
      repeat: q?.repeat ?? LoopMode.off,
    ).withShuffle(q?.shuffle ?? false);
    Notifications.setMediaHandler(_onMediaCommand);
    load(queue!.index);
    if (list != null) return;
    siblingsOfKind(path).then((all) {
      final i = all.indexOf(path);
      if (i < 0 || !active || current != path || queue!.items.length > 1) return; // já trocou de música
      queue = PlayQueue(all, i, repeat: queue!.repeat).withShuffle(queue!.shuffle);
      notifyListeners();
    });
  }

  void setQueue(PlayQueue q, {bool reload = false}) {
    queue = q;
    reload ? load(q.index) : notifyListeners();
  }

  void load(int i) {
    final old = ctrl;
    final c = VideoPlayerController.file(
      File(queue!.items[i]),
      videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true),
    );
    queue = queue!.jump(i);
    ctrl = c;
    _ended = false;
    error = null;
    notifyListeners();
    old?.dispose();
    c.addListener(() => _onTick(c));
    c
        .initialize()
        .then((_) {
          if (!identical(c, ctrl)) return null;
          _tune(c);
          return c.play();
        })
        .catchError((Object e) {
          if (!identical(c, ctrl)) return; // já trocou de faixa
          error = currentL10n.viewerUnsupportedFormat;
          notifyListeners();
          final n = queue!.nextIndex();
          if (n != null && n != queue!.index) return load(n); // pula a faixa ruim
          // Nada mais para tocar: a tela de bloqueio não pode seguir mostrando a faixa anterior.
          if (_sent != null) {
            _sent = null;
            Notifications.mediaStop();
          }
        });
  }

  void _tune(VideoPlayerController c) {
    c.setPlaybackSpeed(speed);
    try {
      c.setProperty('audio.avfilter', audioFilterGraph(gains: eqPresets[eq].gains, boost: boost));
    } on Object {
      // Sem fvp o equalizador simplesmente não se aplica.
    }
  }

  void setSpeed(double s) {
    speed = s;
    ctrl?.setPlaybackSpeed(s);
    notifyListeners();
  }

  void setAudio(int preset, double volume) {
    eq = preset;
    boost = volume;
    final c = ctrl;
    if (c != null && c.value.isInitialized) _tune(c);
  }

  /// Minutos; -1 = no fim da faixa; 0 = desligar.
  void setSleep(int minutes) {
    _sleep?.cancel();
    sleepAtEnd = minutes == -1;
    if (minutes > 0) {
      _sleep = Timer(Duration(minutes: minutes), () {
        ctrl?.pause();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void _onTick(VideoPlayerController c) {
    if (!identical(c, ctrl)) return;
    final v = c.value;
    final finished = v.isInitialized && !v.isPlaying && v.duration > Duration.zero && v.position >= v.duration;
    if (finished && !_ended) {
      _ended = true;
      if (sleepAtEnd) {
        sleepAtEnd = false;
      } else {
        final n = queue!.nextIndex(auto: true);
        if (n == queue!.index) {
          _ended = false;
          c.seekTo(Duration.zero).then((_) => c.play());
        } else if (n != null) {
          return load(n);
        }
      }
    }
    _syncMedia(v);
    notifyListeners();
  }

  void _syncMedia(VideoPlayerValue v) {
    if (!v.isInitialized) return;
    final q = queue!;
    final key = (v.isPlaying, q.index, v.duration.inMilliseconds);
    if (key == _sent) return; // o sistema extrapola a posição; só manda quando algo muda
    _sent = key;
    Notifications.media(
      title: baseName(q.current),
      artist: q.items.length > 1 ? currentL10n.viewerTrackOf(q.index + 1, q.items.length) : 'Nexa Files',
      playing: v.isPlaying,
      duration: v.duration,
      position: v.position,
    );
  }

  /// Tela de bloqueio, notificação e botões do fone.
  void _onMediaCommand(String cmd, int? positionMs) {
    final c = ctrl;
    if (c == null) return;
    switch (cmd) {
      case 'play':
        if (!c.value.isPlaying) toggle();
      case 'pause' || 'stop':
        c.pause();
      case 'next':
        next();
      case 'previous':
        previous();
      case 'seek':
        c.seekTo(Duration(milliseconds: positionMs ?? 0));
        _sent = null;
    }
  }

  void toggle() {
    final c = ctrl;
    if (c == null) return;
    if (c.value.isPlaying) return c.pause().ignore();
    if (_ended) {
      _ended = false;
      c.seekTo(Duration.zero);
    }
    c.play();
  }

  void next() {
    final n = queue?.nextIndex();
    if (n != null) load(n);
  }

  void previous() {
    final pos = ctrl?.value.position ?? Duration.zero;
    // Como nos players comuns: depois de 3 s, "anterior" volta ao início da faixa.
    final p = queue?.previousIndex();
    if (pos > const Duration(seconds: 3) || p == null) {
      ctrl?.seekTo(Duration.zero);
    } else {
      load(p);
    }
  }

  /// Para tudo e esconde o mini player.
  void stop() {
    _sleep?.cancel();
    sleepAtEnd = false;
    ctrl?.dispose();
    ctrl = null;
    queue = null;
    _sent = null;
    Notifications.setMediaHandler(null);
    Notifications.mediaStop();
    notifyListeners();
  }

  /// Uma tela que cobre o mini player abriu ([on]) ou fechou. O vídeo pausa a música.
  /// Fora do build: initState/dispose não podem reconstruir o rodapé na hora.
  void cover(bool on, {bool pause = false}) {
    if (pause) ctrl?.pause();
    final c = ctrl;
    if (!on && c != null) {
      // O vídeo usou a tela de bloqueio enquanto estava aberto: devolve à música.
      Notifications.setMediaHandler(_onMediaCommand);
      _sent = null;
      _syncMedia(c.value);
    }
    scheduleMicrotask(() => covers.value += on ? 1 : -1);
  }
}
