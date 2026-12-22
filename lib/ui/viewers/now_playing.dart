import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fvp/fvp.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/app_state.dart';
import '../../core/audio_filter.dart';
import '../../core/fs.dart';
import '../../core/lyrics.dart';
import '../../core/notifications.dart';
import '../../core/platform_bridge.dart';
import '../../core/play_queue.dart';
import '../../core/resume_store.dart';
import '../../core/thumbs.dart';
import '../../l10n/l10n.dart';
import '../vault/vault_open.dart';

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
  (bool, int, int, bool, double)? _sent; // último estado enviado à MediaSession

  /// Tags da faixa atual (chaves em minúsculas: title, artist, album…) e a capa embutida.
  Map<String, String> tags = const {};
  Uint8List? art;
  List<LyricLine> lyrics = const [];

  String? _path; // arquivo do [ctrl]

  /// Próxima faixa já aberta nos últimos segundos da atual: a troca não espera abrir o arquivo (quase gapless).
  // shortcut: ainda há o instante da troca de player; gapless exato pede o setNext do libmdk num player só.
  ({String path, VideoPlayerController ctrl, Future<void> ready})? _next;

  static const _preloadBefore = Duration(seconds: 4);

  void _dropNext() {
    _next?.ctrl.dispose();
    _next = null;
  }

  Duration _savedAt = Duration.zero;

  /// Faixa decifrada do cofre: o nome não sai do app (tela de bloqueio, posição salva) e a música
  /// para antes de o cofre apagar a cópia ao trancar.
  bool get _private => _path != null && VaultOpen.contains(_path!);
  Future<void> Function()? _vaultCloser;

  /// Registra (ou tira) o fechamento junto com os editores do cofre: [VaultOpen.finish] espera por
  /// ele antes de apagar a cópia decifrada, então trancar para o som e solta o arquivo (no Windows,
  /// arquivo aberto não pode ser apagado).
  void _watchVault() {
    final closer = _vaultCloser;
    if (_private && closer == null) {
      VaultOpen.unsaved.add(_vaultCloser = stop);
    } else if (!_private && closer != null) {
      VaultOpen.unsaved.remove(closer);
      _vaultCloser = null;
    }
  }

  /// Só faixas longas (audiolivro, podcast, aula) lembram a posição; música curta começa do início.
  static const resumeMin = Duration(minutes: 10);

  void _saveResume() {
    final c = ctrl, path = _path;
    if (c == null || path == null || _private || !c.value.isInitialized || c.value.duration < resumeMin) return;
    _savedAt = c.value.position;
    ResumeStore.save(path, c.value.position, c.value.duration);
  }

  /// Telas que cobrem o mini player (a do próprio player e a de vídeo).
  final covers = ValueNotifier(0);

  bool get active => queue != null && ctrl != null;
  String get current => queue!.current;
  String get title {
    final name = baseName(current), dot = name.lastIndexOf('.');
    return tags['title'] ?? (dot > 0 ? name.substring(0, dot) : name); // sem a extensão, como nos players
  }

  /// "Artista · Álbum", quando o arquivo tem essas tags.
  String? get subtitle {
    final parts = [?tags['artist'] ?? tags['album_artist'], ?tags['album']];
    return parts.isEmpty ? null : parts.join(' · ');
  }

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
    _saveResume();
    final old = ctrl;
    final pre = _next?.path == queue!.items[i] ? _next : null;
    if (pre == null) _dropNext();
    _next = null;
    final c =
        pre?.ctrl ??
        VideoPlayerController.file(
          File(queue!.items[i]),
          videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true),
        );
    queue = queue!.jump(i);
    ctrl = c;
    _path = queue!.current;
    _watchVault();
    _savedAt = Duration.zero;
    _ended = false;
    error = null;
    tags = const {};
    art = null;
    lyrics = const [];
    notifyListeners();
    old?.dispose();
    c.addListener(() => _onTick(c));
    (pre?.ready ?? c.initialize())
        .then((_) async {
          if (!identical(c, ctrl)) return;
          tags = _readTags(c);
          _loadArt(c);
          final path = _path!;
          loadLyrics(path, tags).then((l) {
            if (!identical(c, ctrl) || l.isEmpty) return;
            lyrics = l;
            notifyListeners();
          });
          _tune(c);
          final d = c.value.duration;
          if (d >= resumeMin && AppState.instance.settings.resumePlayback && !_private) {
            final at = await ResumeStore.get(_path!);
            if (at != null && at < d && identical(c, ctrl)) await c.seekTo(at);
          }
          if (identical(c, ctrl)) await c.play();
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

  static Map<String, String> _readTags(VideoPlayerController c) {
    try {
      final info = c.getMediaInfo();
      final all = {...?info?.metadata, ...?info?.audio?.firstOrNull?.metadata};
      return {
        for (final e in all.entries)
          if (e.value.trim().isNotEmpty) e.key.toLowerCase(): e.value.trim(),
      };
    } on Object {
      return const {}; // sem fvp: fica o nome do arquivo
    }
  }

  void _loadArt(VideoPlayerController c) {
    final path = current;
    if (!hasMediaThumb(path)) return;
    mediaThumb(path, 512).then((b) {
      if (b == null || !identical(c, ctrl)) return;
      art = b;
      _sent = null; // reenvia à tela de bloqueio com a capa
      _syncMedia(c.value);
      notifyListeners();
    });
  }

  void _tune(VideoPlayerController c) {
    c.setPlaybackSpeed(speed);
    try {
      c.setProperty(
        'audio.avfilter',
        audioFilterGraph(gains: eqPresets[eq].gains, boost: boost * replayGainFactor(tags)),
      );
    } on Object {
      // Sem fvp o equalizador simplesmente não se aplica.
    }
  }

  void setSpeed(double s) {
    speed = s;
    ctrl?.setPlaybackSpeed(s);
    _sent = null;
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
      if (v.duration >= resumeMin && !_private) ResumeStore.save(_path!, v.duration, v.duration); // ouviu tudo: esquece
      _savedAt = v.position;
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
    if (v.isPlaying && _next == null && v.duration - v.position <= _preloadBefore) _preloadNext();
    // Salva de tempos em tempos: se o sistema fechar o app, a posição não se perde.
    if (v.isPlaying && (v.position - _savedAt).abs() > const Duration(seconds: 30)) _saveResume();
    _syncMedia(v);
    notifyListeners();
  }

  void _preloadNext() {
    final n = queue!.nextIndex(auto: true);
    if (n == null || n == queue!.index) return;
    final path = queue!.items[n];
    final c = VideoPlayerController.file(
      File(path),
      videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true),
    );
    // Falhou ao abrir: na troca, load() tenta de novo do jeito normal e mostra o erro.
    _next = (path: path, ctrl: c, ready: c.initialize());
    _next!.ready.catchError((Object _) {
      if (identical(_next?.ctrl, c)) _dropNext();
    });
  }

  void _syncMedia(VideoPlayerValue v) {
    if (!v.isInitialized) return;
    final q = queue!;
    final key = (v.isPlaying, q.index, v.duration.inMilliseconds, art != null, speed);
    if (key == _sent) return; // o sistema extrapola a posição; só manda quando algo muda
    _sent = key;
    // Do cofre: a tela de bloqueio é pública (qualquer um vê sem desbloquear), então nada de nome ou capa.
    final private = _private;
    Notifications.media(
      title: private ? currentL10n.vaultTitle : title,
      artist: private
          ? 'Nexa Files'
          : subtitle ?? (q.items.length > 1 ? currentL10n.viewerTrackOf(q.index + 1, q.items.length) : 'Nexa Files'),
      speed: speed,
      art: private ? null : art,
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
    if (c.value.isPlaying) {
      _saveResume();
      return c.pause().ignore();
    }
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

  /// Para tudo e esconde o mini player. Termina quando o player soltou o arquivo.
  Future<void> stop() async {
    _saveResume();
    _sleep?.cancel();
    sleepAtEnd = false;
    final c = ctrl;
    ctrl = null;
    _dropNext();
    _path = null;
    _watchVault();
    queue = null;
    _sent = null;
    Notifications.setMediaHandler(null);
    Notifications.mediaStop();
    notifyListeners();
    // Sem esperar para sempre: um decodificador empacado não pode segurar o trancamento do cofre.
    await c?.dispose().timeout(const Duration(seconds: 3), onTimeout: () {}).catchError((Object _) {});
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
