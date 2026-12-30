import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/media_tools.dart' show mediaClock;
import '../../core/recorder.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart';
import '../speech/speech_page.dart';
import '../viewers/now_playing.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';
import 'recorder_page.dart' show recordingsDir;

/// As gravações feitas aqui, mais novas primeiro.
class RecordingsPage extends StatefulWidget {
  const RecordingsPage({super.key, @visibleForTesting this.dir});
  final String? dir;

  @override
  State<RecordingsPage> createState() => _RecordingsPageState();
}

class _RecordingsPageState extends State<RecordingsPage> {
  List<Recording>? _all;
  String? _error;

  String get _dir => widget.dir ?? recordingsDir();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = await RecordingMarks.list(_dir);
      if (mounted) setState(() => _all = all);
    } on FileSystemException catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    }
  }

  Future<void> _open(Recording r) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RecordingPage(path: r.path)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, all = _all;
    return Scaffold(
      appBar: AppBar(title: Text(l.recList)),
      body: _error != null
          ? EmptyState(icon: Icons.error_outline_rounded, title: l.recCannotList, message: _error)
          : all == null
          ? const Center(child: CircularProgressIndicator())
          : all.isEmpty
          ? EmptyState(
              icon: Icons.mic_rounded,
              title: l.recNone,
              message: l.recNoneHint(AppState.instance.friendlyPath(_dir)),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: all.length,
              itemBuilder: (context, i) {
                final r = all[i];
                return ListTile(
                  leading: const IconBadge(Icons.mic_rounded, Color(0xFFF43F5E)),
                  title: Text(nameWithoutExtension(r.path), maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    [
                      formatRelativeDate(r.modified),
                      formatBytes(r.size),
                      if (r.marks.isNotEmpty) l.recMarks(r.marks.length),
                    ].join(' · '),
                  ),
                  trailing: const LineIcon(Icons.chevron_right_rounded),
                  onTap: () => _open(r),
                );
              },
            ),
    );
  }
}

String nameWithoutExtension(String path) {
  final name = baseName(path), dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(0, dot) : name;
}

/// Uma gravação: ouvir, pular para uma marca, passar para texto, enviar.
class RecordingPage extends StatefulWidget {
  const RecordingPage({super.key, required this.path});
  final String path;

  @override
  State<RecordingPage> createState() => _RecordingPageState();
}

class _RecordingPageState extends State<RecordingPage> {
  late String _path = widget.path;
  List<RecordingMark> _marks = const [];
  VideoPlayerController? _player;
  double? _drag;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    unawaited(_player?.dispose());
    super.dispose();
  }

  Future<void> _load() async {
    final marks = await RecordingMarks.of(_path);
    if (!mounted) return;
    setState(() => _marks = marks);
    final c = VideoPlayerController.file(File(_path));
    try {
      await c.initialize();
      if (!mounted) return await c.dispose();
      setState(() => _player = c);
    } on Object {
      await c.dispose();
    }
  }

  Future<void> _toggle() async {
    final c = _player!;
    if (c.value.isPlaying) return c.pause();
    if (c.value.position >= c.value.duration) await c.seekTo(Duration.zero);
    await NowPlaying.instance.ctrl?.pause();
    await c.play();
  }

  Future<void> _jump(RecordingMark m) async {
    await _player?.seekTo(m.at);
    await _player?.play();
  }

  Future<void> _rename() async {
    final l = context.l10n;
    final name = await promptText(context, l.rename, initial: nameWithoutExtension(_path), ok: l.save);
    if (name == null || !mounted) return;
    final clean = name.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
    if (clean.isEmpty || clean == nameWithoutExtension(_path)) return;
    try {
      final to = await uniquePath(parentOf(_path), '$clean.m4a');
      await File(_path).rename(to); // o que está tocando segue tocando: o arquivo aberto é o mesmo
      await RecordingMarks.moved(_path, to);
      AppState.instance.pathsMoved({_path: to});
      if (mounted) setState(() => _path = to);
    } on FileSystemException catch (e) {
      if (mounted) showSnack(context, describeError(e));
    }
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context), gone = await deleteFlow(context, [_path]);
    if (gone.isNotEmpty) nav.pop(); // as marcas ficam: da lixeira ela pode voltar
  }

  Future<void> _share() async {
    final e = await statEntry(_path);
    if (e != null && mounted) await shareEntries([e], context: context);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme, c = _player;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          nameWithoutExtension(_path),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          IconButton(tooltip: l.rename, icon: const LineIcon(Icons.edit_rounded), onPressed: _rename),
          IconButton(tooltip: l.delete, icon: const LineIcon(Icons.delete_outline_rounded), onPressed: _delete),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (c != null) ListenableBuilder(listenable: c, builder: (_, _) => _playback(c, scheme)),
                      const SizedBox(height: 16),
                      for (final m in _marks) ...[
                        Divider(height: 1, color: scheme.outlineVariant),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Text(
                            mediaClock(m.at).padLeft(5, '0'),
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: scheme.primary),
                          ),
                          title: Text(m.name),
                          onTap: c == null ? null : () => _jump(m),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [
                      if (speechSupported)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                          onPressed: () {
                            c?.pause();
                            Navigator.of(context)
                                .push(MaterialPageRoute<void>(builder: (_) => SpeechPage(path: _path)));
                          },
                          icon: const LineIcon(Icons.subtitles_rounded),
                          label: Text(l.recToText),
                        ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: _share,
                        icon: const LineIcon(Icons.share_rounded),
                        label: Text(l.share),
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

  Widget _playback(VideoPlayerController c, ColorScheme scheme) {
    final v = c.value, total = v.duration.inMilliseconds.toDouble();
    final at = (_drag ?? v.position.inMilliseconds.toDouble()).clamp(0.0, total);
    final small = TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant);
    return Column(
      children: [
        const SizedBox(height: 12),
        SizedBox.square(
          dimension: 76,
          child: IconButton.filled(
            tooltip: v.isPlaying ? context.l10n.recPause : context.l10n.recListen,
            icon: LineIcon(
              v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 32,
              color: scheme.onPrimary,
            ),
            onPressed: _toggle,
          ),
        ),
        const SizedBox(height: 12),
        Slider(
          value: at,
          max: total <= 0 ? 1 : total,
          onChanged: (ms) => setState(() => _drag = ms),
          onChangeEnd: (ms) async {
            await c.seekTo(Duration(milliseconds: ms.round()));
            if (mounted) setState(() => _drag = null);
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(mediaClock(Duration(milliseconds: at.round())), style: small),
              Text(mediaClock(v.duration), style: small),
            ],
          ),
        ),
      ],
    );
  }
}
