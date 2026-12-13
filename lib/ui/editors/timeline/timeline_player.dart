import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:video_player/video_player.dart';

import '../../../core/timeline.dart';

/// Prévia do projeto: toca os trechos em sequência, com as músicas junto. As transições só aparecem no vídeo exportado.
class TimelinePlayer extends ChangeNotifier {
  TimelinePlayer(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  static const _drift = Duration(milliseconds: 250);

  late final Ticker _ticker;
  final _players = <String, VideoPlayerController>{}; // por arquivo
  final _starting = <String>{}; // buscando o ponto para tocar
  final _broken = <String>{}; // não abriram: contam o tempo com a tela preta
  Timeline _timeline = const Timeline();
  Duration _last = Duration.zero;
  int _clip = -1; // id do trecho já preparado no player
  bool _seeking = false, _seekAgain = false, _disposed = false;

  Duration position = Duration.zero;
  bool get playing => _ticker.isActive;

  int get index => _timeline.at(position).$1;
  TimelineClip? get clip => index < 0 ? null : _timeline.clips[index];

  /// Player do trecho na tela, ou null se for foto ou ainda estiver abrindo.
  VideoPlayerController? get video {
    final c = clip;
    final p = c == null || c.isPhoto ? null : _players[c.path];
    return p != null && p.value.isInitialized ? p : null;
  }

  set timeline(Timeline t) {
    _timeline = t;
    if (t.clips.isEmpty) pause(); // apagou o último com a prévia tocando
    if (position > t.total) position = t.total;
    _clip = -1;
    _dropUnused();
    unawaited(_show());
  }

  void play() {
    if (playing || _timeline.clips.isEmpty) return;
    if (position >= _timeline.total - const Duration(milliseconds: 50)) position = Duration.zero;
    _last = Duration.zero;
    _clip = -1;
    _ticker.start();
    notifyListeners();
  }

  void pause() {
    if (!playing) return;
    _ticker.stop();
    for (final p in _players.values) {
      unawaited(p.pause());
    }
    _clip = -1;
    notifyListeners();
  }

  void seek(Duration t) {
    position = t < Duration.zero ? Duration.zero : (t > _timeline.total ? _timeline.total : t);
    _clip = -1;
    notifyListeners();
    if (!playing) unawaited(_show());
  }

  /// Mostra o quadro de [position] parado. Pedidos durante uma busca viram um só, o mais recente.
  Future<void> _show() async {
    if (_seeking) {
      _seekAgain = true;
      return;
    }
    _seeking = true;
    do {
      _seekAgain = false;
      final (i, at) = _timeline.at(position);
      if (i < 0 || _timeline.clips[i].isPhoto) continue;
      final path = _timeline.clips[i].path;
      final fresh = !_players.containsKey(path);
      final p = await _open(path);
      // Recém-aberto, o quadro só aparece se a busca vier depois de o vídeo estar na tela.
      if (fresh) await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!_disposed && !playing) await p?.seekTo(at);
    } while (_seekAgain && !_disposed);
    _seeking = false;
    if (!_disposed) notifyListeners();
  }

  Future<VideoPlayerController?> _open(String path) async {
    final have = _players[path];
    if (have != null) return have.value.isInitialized ? have : null;
    final p = VideoPlayerController.file(
      File(path),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true), // vídeo e música tocam juntos
    );
    _players[path] = p;
    try {
      await p.initialize();
    } on Object catch (e) {
      debugPrint('prévia: $path não abriu ($e)'); // a exportação mostra o erro
      _broken.add(path);
      return null;
    }
    if (_disposed) return null;
    notifyListeners();
    return p;
  }

  /// Mantém abertos só o trecho atual, o próximo e as músicas: cada player segura um decodificador.
  void _dropUnused() {
    final i = index;
    final keep = {
      if (i >= 0)
        for (final c in _timeline.clips.skip(i).take(2))
          if (!c.isPhoto) c.path,
      for (final s in _timeline.spans.whereType<MusicSpan>()) s.path,
    };
    for (final path in _players.keys.toSet().difference(keep)) {
      _close(_players.remove(path)!);
    }
  }

  /// Fechar um vídeo logo depois de abrir derruba o app: o libmdk 0.40 ainda está lendo o arquivo.
  // shortcut: espera fixa; trocar por dispose() direto quando o libmdk corrigir.
  static void _close(VideoPlayerController p) {
    if (p.value.isInitialized) unawaited(p.pause());
    Timer(const Duration(seconds: 2), () => unawaited(p.dispose()));
  }

  void _tick(Duration elapsed) {
    final dt = elapsed - _last;
    _last = elapsed;
    final (i, at) = _timeline.at(position);
    final c = _timeline.clips[i];
    if (_clip != c.id) {
      _start(i, at);
      return;
    }
    if (c.isPhoto || _broken.contains(c.path)) {
      position += dt;
    } else {
      final p = _players[c.path];
      if (p == null || !p.value.isInitialized || p.value.isBuffering) return; // espera o vídeo
      if (!p.value.isPlaying && !p.value.isCompleted) {
        unawaited(_playClip(c, at));
        return;
      }
      position += dt;
      // O relógio é nosso, para a linha andar lisa; o player só corrige quando se afasta.
      final real = _timeline.startOf(i) + (p.value.position - c.start) * (1 / c.speed);
      if (p.value.isPlaying && (real - position).abs() > _drift) position = real;
    }
    if (position >= _timeline.total) {
      position = _timeline.total;
      pause();
    }
    _syncMusic();
    notifyListeners();
  }

  void _start(int i, Duration at) {
    final c = _timeline.clips[i];
    _clip = c.id;
    _dropUnused();
    for (final other in _timeline.clips) {
      if (other.path != c.path) unawaited(_players[other.path]?.pause());
    }
    if (!c.isPhoto) unawaited(_playClip(c, at));
    if (i + 1 < _timeline.clips.length && !_timeline.clips[i + 1].isPhoto) {
      unawaited(_open(_timeline.clips[i + 1].path)); // já deixa o próximo aberto
    }
  }

  Future<void> _playClip(TimelineClip c, Duration at) async {
    final p = await _open(c.path);
    if (p == null || !_starting.add(c.path)) return;
    try {
      // Emenda de um corte simples: o player já está no ponto, buscar de novo só engasgaria.
      if (!p.value.isPlaying || (p.value.position - at).abs() > _drift) await p.seekTo(at);
      await p.setVolume(c.volume.clamp(0, 1));
      await p.setPlaybackSpeed(c.speed);
      if (playing && _clip == c.id) await p.play();
    } finally {
      _starting.remove(c.path);
    }
  }

  void _syncMusic() {
    for (final s in _timeline.spans.whereType<MusicSpan>()) {
      final on = playing && position >= s.start && position < s.end;
      final p = _players[s.path];
      if (p == null) {
        if (on) unawaited(_open(s.path));
        continue;
      }
      if (!p.value.isInitialized || p.value.isPlaying == on) continue;
      if (!on) {
        unawaited(p.pause());
        continue;
      }
      if (_starting.add(s.path)) unawaited(_playMusic(s, p).whenComplete(() => _starting.remove(s.path)));
    }
  }

  Future<void> _playMusic(MusicSpan s, VideoPlayerController p) async {
    final into = (position - s.start).inMicroseconds % (s.source.inMicroseconds + 1);
    await p.setLooping(true);
    await p.setVolume(s.volume.clamp(0, 1));
    await p.seekTo(Duration(microseconds: into));
    if (playing) await p.play();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    for (final p in _players.values) {
      _close(p);
    }
    super.dispose();
  }
}
