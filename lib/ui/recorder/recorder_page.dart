import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/fs.dart';
import '../../core/media_tools.dart' show mediaClock;
import '../../core/notifications.dart';
import '../../core/recorder.dart';
import '../../l10n/l10n.dart';
import '../home/hub_tools.dart' show primaryRoot;
import '../viewers/now_playing.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'recordings_page.dart';

String recordingsDir() => joinPath(joinPath(primaryRoot(), 'Recordings'), 'Nexa');

/// Já há um gravador aberto: a notificação só volta para ele.
bool recorderOpen = false;

const _red = Color(0xFFF43F5E);

/// Grava a voz. Sair da tela não para: quem para é o botão, aqui ou na notificação.
class RecorderPage extends StatefulWidget {
  const RecorderPage({super.key});

  @override
  State<RecorderPage> createState() => _RecorderPageState();
}

class _RecorderPageState extends State<RecorderPage> {
  RecorderState _now = recorderIdle;
  List<RecordingMark> _marks = const [];
  final _levels = <double>[]; // um por batida do relógio, os últimos da tela
  Timer? _clock;
  bool _busy = false;
  late final AppLifecycleListener _life;

  static const _bars = 56;

  @override
  void initState() {
    super.initState();
    recorderOpen = true;
    Recorder.listen(_changed);
    _life = AppLifecycleListener(onResume: _sync, onHide: () => _clock?.cancel());
    _open();
  }

  @override
  void dispose() {
    recorderOpen = false;
    Recorder.listen(null);
    _clock?.cancel();
    _life.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    await _sync();
    try {
      final saved = await Recorder.recover();
      if (mounted && saved.isNotEmpty) showSnack(context, context.l10n.recRecovered(saved.length));
    } on PlatformException catch (e) {
      debugPrint('gravador: $e');
    }
  }

  Future<void> _sync() async {
    try {
      final now = await Recorder.state();
      if (!mounted) return;
      if (now.on && _marks.isEmpty) {
        final marks = await RecordingMarks.of(now.path);
        if (mounted) setState(() => _marks = marks);
      }
      _changed(now);
    } on PlatformException catch (e) {
      debugPrint('gravador: $e');
    }
  }

  void _changed(RecorderState s) {
    if (!mounted) return;
    final ended = _now.on && !s.on && !_busy; // parou pela notificação
    setState(() {
      _now = s;
      if (ended) {
        _marks = const [];
        _levels.clear();
      }
    });
    if (ended) showSnack(context, context.l10n.recSaved, action: (context.l10n.photoSee, _list));
    _clock?.cancel();
    if (s.on && !s.paused) _clock = Timer.periodic(const Duration(milliseconds: 90), (_) => _tick());
  }

  Future<void> _tick() async {
    final s = await Recorder.state();
    if (!mounted || !_now.on || _now.paused || !s.on) return;
    setState(() {
      _now = s;
      // A fala fica numa faixa baixa: a raiz a deixa visível.
      _levels.add(sqrt(s.level));
      if (_levels.length > _bars) _levels.removeAt(0);
    });
  }

  void _failed(Object e) {
    debugPrint('gravador: $e');
    if (mounted) showSnack(context, context.l10n.recFailed);
  }

  Future<void> _start() async {
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      final mic = await Permission.microphone.request();
      if (!mounted) return;
      if (!mic.isGranted) {
        showSnack(context, l.recNeedMic, action: mic.isPermanentlyDenied ? (l.settings, openAppSettings) : null);
        return;
      }
      await NowPlaying.instance.ctrl?.pause(); // a música do próprio app entraria na gravação
      await Notifications.askOnce(); // é por ela que se para com a tela apagada
      final dir = recordingsDir();
      await Directory(dir).create(recursive: true);
      final path = await uniquePath(dir, recordingName(l.recName, DateTime.now()));
      _levels.clear();
      _marks = const [];
      _changed(await Recorder.start(path));
    } on Object catch (e) {
      _failed(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pause() async {
    try {
      _changed(await Recorder.pause());
    } on PlatformException catch (e) {
      _failed(e);
    }
  }

  Future<void> _stop() async {
    setState(() => _busy = true);
    _clock?.cancel();
    final wanted = _now.path;
    try {
      final path = await Recorder.stop();
      // O nome pode ter mudado, e o tamanho só se sabe agora.
      if (path != wanted) await RecordingMarks.moved(wanted, path);
      await RecordingMarks.save(path, _marks, size: await File(path).length());
      if (!mounted) return;
      setState(() {
        _now = recorderIdle;
        _marks = const [];
        _levels.clear();
      });
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RecordingPage(path: path)));
    } on Object catch (e) {
      _failed(e);
      await _sync();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _mark() {
    HapticFeedback.selectionClick().ignore();
    setState(() => _marks = [..._marks, RecordingMark(_now.time, context.l10n.recMark(_marks.length + 1))]);
    RecordingMarks.save(_now.path, _marks).ignore(); // já fica guardada, se a gravação for cortada
  }

  Future<void> _rename(int i) async {
    final l = context.l10n, mark = _marks[i];
    final name = await promptText(context, l.recMarkName, initial: mark.name, ok: l.save);
    if (name == null || name.trim().isEmpty || !mounted || !_marks.contains(mark)) return;
    setState(() => _marks = [for (final m in _marks) identical(m, mark) ? RecordingMark(m.at, name.trim()) : m]);
    await RecordingMarks.save(_now.path, _marks);
  }

  void _list() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RecordingsPage()));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    final on = _now.on, paused = _now.paused, saving = _now.saving || (_busy && on);
    final status = saving
        ? l.recSaving
        : !on
        ? l.recReady
        : paused
        ? l.recPaused
        : l.recOn;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.recTitle),
        actions: [IconButton(tooltip: l.recList, icon: const LineIcon(Icons.menu_rounded), onPressed: _list)],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          mediaClock(_now.on || saving ? _now.time : Duration.zero).padLeft(5, '0'),
                          style: const TextStyle(
                            fontSize: 64,
                            fontWeight: FontWeight.w300,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Semantics(
                        liveRegion: true,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 6,
                          children: [
                            if (on && !paused && !saving)
                              const DecoratedBox(
                                decoration: BoxDecoration(color: _red, shape: BoxShape.circle),
                                child: SizedBox.square(dimension: 10),
                              ),
                            Flexible(
                              child: Text(
                                status,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: on && !paused && !saving ? _red : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      ExcludeSemantics(
                        child: Container(
                          height: 110,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: _Levels(List.of(_levels), _bars, scheme.primary, scheme.outlineVariant),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (final (i, m) in _marks.indexed) ...[
                        Divider(height: 1, color: scheme.outlineVariant),
                        InkWell(
                          onTap: () => _rename(i),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Row(
                              spacing: 14,
                              children: [
                                Text(
                                  mediaClock(m.at).padLeft(5, '0'),
                                  style: TextStyle(fontWeight: FontWeight.w600, color: scheme.primary),
                                ),
                                Expanded(child: Text(m.name)),
                                LineIcon(Icons.edit_rounded, size: 16, color: scheme.onSurfaceVariant),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 30,
                    children: [
                      _side(Icons.location_on_rounded, l.recMarkNow, on && !saving ? _mark : null),
                      SizedBox.square(
                        dimension: 86,
                        child: IconButton(
                          tooltip: on ? l.recStop : l.recStart,
                          style: IconButton.styleFrom(
                            backgroundColor: _red,
                            disabledBackgroundColor: _red.withValues(alpha: .4),
                          ),
                          icon: LineIcon(on ? Icons.stop_rounded : Icons.mic_rounded, size: 34, color: Colors.white),
                          onPressed: _busy || saving ? null : (on ? _stop : _start),
                        ),
                      ),
                      _side(
                        paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                        paused ? l.recResume : l.recPause,
                        on && !saving ? _pause : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _side(IconData icon, String label, VoidCallback? onTap) => SizedBox.square(
    dimension: 58,
    child: IconButton.outlined(tooltip: label, icon: LineIcon(icon, size: 22), onPressed: onTap),
  );
}

/// O som dos últimos segundos; o que ainda não veio fica apagado.
class _Levels extends CustomPainter {
  const _Levels(this.levels, this.count, this.color, this.rest);
  final List<double> levels;
  final int count;
  final Color color, rest;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / count, paint = Paint()..strokeCap = StrokeCap.round;
    paint.strokeWidth = min(3, step * .55);
    for (var i = 0; i < count; i++) {
      final on = i < levels.length;
      final h = max(4.0, (on ? levels[i] : 0) * size.height), x = step * (i + .5);
      paint.color = on ? color : rest;
      canvas.drawLine(Offset(x, (size.height - h) / 2), Offset(x, (size.height + h) / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_Levels old) => old.levels.length != levels.length || !identical(old.levels, levels);
}
