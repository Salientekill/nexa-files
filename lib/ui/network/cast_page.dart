import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/fs.dart';
import '../../core/notifications.dart';
import '../../l10n/l10n.dart';
import '../../network/dlna.dart';
import '../../network/media_server.dart';
import '../viewers/subtitle_files.dart' show captionsFor, toSrt;
import '../viewers/video_controls.dart' show formatClock;
import '../widgets/common.dart';
import '../home/hub_tools.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// Transmitir para TV (DLNA): escolhe a TV e vira um controle remoto (tocar, pausar, avançar, parar).
class CastPage extends StatefulWidget {
  const CastPage({super.key, required this.path, this.startAt, this.subtitle, this.findSubtitle = true});
  final String path;
  final Duration? startAt; // vindo do player: continua de onde estava
  final ({String name, String srt})? subtitle; // a que estava ligada no player
  final bool findSubtitle; // procura a legenda do vídeo quando [subtitle] não vem

  @override
  State<CastPage> createState() => _CastPageState();
}

class _CastPageState extends State<CastPage> {
  final _server = MediaServer();
  List<DlnaRenderer>? _renderers;
  DlnaControl? _ctl;
  Timer? _poll;
  Duration _pos = Duration.zero, _dur = Duration.zero;
  bool _playing = false, _busy = false, _polling = false;
  int _silent = 0, _reconnects = 0; // consultas seguidas sem resposta; voltas tentadas nesta queda
  bool _reconnecting = false;
  String? _trouble;
  ({String name, String srt})? _sub;
  String? _url, _subUrl;
  final _notice = Notifications.newId();
  String? _error;

  @override
  void initState() {
    super.initState();
    _discover();
  }

  @override
  void dispose() {
    _poll?.cancel();
    unawaited(Notifications.cancel(_notice));
    // O servidor de mídia fecha junto com a tela: a TV não teria mais de onde ler, então para.
    final ctl = _ctl;
    if (ctl != null) ctl.stop().catchError((_) {}).whenComplete(ctl.close);
    _server.close();
    super.dispose();
  }

  Future<void> _discover() async {
    setState(() {
      _renderers = null;
      _error = null;
    });
    try {
      final r = await discoverRenderers(
        onFound: (list) {
          if (mounted) setState(() => _renderers = list);
        },
      );
      if (mounted) setState(() => _renderers = r);
    } on Object catch (e) {
      if (mounted) setState(() => _error = context.l10n.netCastSearchFailed(describeError(e)));
    }
  }

  Future<void> _cast(DlnaRenderer r) async {
    setState(() => _busy = true);
    final ctl = DlnaControl(r);
    try {
      _hold(r.name); // já na conexão: uma TV lenta leva quase um minuto, e o celular não pode dormir antes
      final url = await _server.publish(widget.path);
      final sub = _sub = await _subtitle();
      _url = url;
      _subUrl = sub == null ? null : await _server.publishSubtitle(sub.srt, url);
      await ctl.load(url, baseName(widget.path), MediaServer.mimeOf(widget.path), subtitle: _subUrl);
      if (widget.startAt != null && widget.startAt! > const Duration(seconds: 5)) {
        await Future<void>.delayed(const Duration(seconds: 2)); // a TV precisa começar antes de aceitar o avanço
        await ctl.seek(widget.startAt!).catchError((_) {});
      }
      if (!mounted) return ctl.close();
      _ctl?.close();
      setState(() {
        _ctl = ctl;
        _playing = true;
        _silent = _reconnects = 0;
        _trouble = null;
      });
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
    } on Object catch (e) {
      ctl.close();
      if (_ctl == null) unawaited(Notifications.cancel(_notice));
      if (mounted) showSnack(context, _reason(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _reason(Object e) => switch (e) {
    DlnaPermanentException(:final message) => message,
    TimeoutException() || SocketException() => context.l10n.netCastTimeout,
    _ => describeError(e),
  };

  /// Quem manda o vídeo é o celular: com a tela apagada o Android o faria dormir, e a TV perderia a conexão.
  void _hold(String tv) {
    final l = context.l10n;
    unawaited(Notifications.askOnce());
    unawaited(
      Notifications.show(
        _notice,
        title: l.netCastNotice(tv),
        text: baseName(widget.path),
        ongoing: true,
        server: true,
        action: l.netStop,
        onAction: () {
          if (mounted) _stop();
        },
      ),
    );
  }

  Future<void> _stop() async {
    await _act((c) => c.stop());
    if (mounted) Navigator.pop(context);
  }

  Future<void> _refresh() async {
    final ctl = _ctl;
    if (ctl == null || _polling || _reconnecting) return; // TV lenta: não empilha consultas
    _polling = true;
    try {
      final p = await ctl.position();
      final state = await ctl.state();
      if (!mounted) return;
      setState(() {
        _silent = _reconnects = 0; // o limite de voltas é por queda, não pela sessão inteira
        _trouble = null;
        if (p != null) {
          _pos = p.$1;
          _dur = p.$2;
        }
        _playing = state == 'PLAYING' || state == 'TRANSITIONING';
      });
    } on DlnaPermanentException {
      _silent = 0; // respondeu que não sabe a posição: está viva, e abrir de novo faria o vídeo recomeçar
    } on Object {
      // TV ocupada ou desligada: tenta de novo na próxima rodada
      // Várias seguidas é queda de verdade.
      if (mounted) {
        setState(() => _silent++);
        if (_silent >= 5) await _reconnect(ctl);
      }
    } finally {
      _polling = false;
    }
  }

  /// A TV sumiu: abre o vídeo de novo na última posição conhecida, no máximo duas vezes por queda.
  Future<void> _reconnect(DlnaControl ctl) async {
    final url = _url;
    if (url == null || _reconnecting) return;
    final l = context.l10n, at = _pos, playing = _playing;
    _silent = 0;
    if (_reconnects >= 2) return setState(() => _trouble = l.netCastReconnectFailed);
    _reconnects++;
    setState(() {
      _reconnecting = true;
      _trouble = l.netCastReconnecting;
    });
    try {
      await ctl.load(url, baseName(widget.path), MediaServer.mimeOf(widget.path), subtitle: _subUrl);
      if (at > const Duration(seconds: 5)) {
        await Future<void>.delayed(const Duration(seconds: 2)); // a TV precisa começar antes de aceitar o avanço
        await ctl.seek(at).catchError((_) {});
      }
      if (!playing) await ctl.pause().catchError((_) {}); // estava pausado: não volta a tocar sozinho
      if (mounted) setState(() => _trouble = null);
    } on Object {
      if (mounted) setState(() => _trouble = l.netCastReconnectFailed);
    } finally {
      _reconnecting = false;
      if (mounted) setState(() {});
    }
  }

  /// A do player ou, sem ele, a que está guardada ou ao lado do vídeo. Uma legenda ruim não impede de transmitir.
  Future<({String name, String srt})?> _subtitle() async {
    if (widget.subtitle != null || !widget.findSubtitle) return widget.subtitle;
    if (!MediaServer.mimeOf(widget.path).startsWith('video/')) return null;
    try {
      final found = await captionsFor(widget.path);
      return found == null ? null : (name: found.name, srt: toSrt(found.captions.captions));
    } on Object {
      return null;
    }
  }

  Future<void> _act(Future<void> Function(DlnaControl c) op) async {
    final c = _ctl;
    // Voltando à TV: um comando agora brigaria com a abertura do vídeo.
    if (c == null || _reconnecting) return;
    try {
      await op(c);
      await _refresh();
    } on Object catch (e) {
      if (mounted) showSnack(context, _reason(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctl = _ctl;
    return Scaffold(
      appBar: AppBar(
        title: Text(ctl == null ? context.l10n.netCastTitle : ctl.renderer.name),
        actions: [
          if (ctl == null)
            IconButton(
              tooltip: context.l10n.netSearchAgain,
              icon: const LineIcon(Icons.refresh_rounded),
              onPressed: _discover,
            ),
        ],
      ),
      body: ctl != null ? _remote(ctl) : _picker(),
    );
  }

  Widget _picker() {
    final list = _renderers;
    if (_error != null) return EmptyState(icon: Icons.cast_rounded, title: _error!);
    if (list == null || _busy) {
      return EmptyState(
        icon: Icons.cast_rounded,
        title: _busy ? context.l10n.netCastConnecting : context.l10n.netCastSearching,
      );
    }
    if (list.isEmpty) {
      return EmptyState(
        icon: Icons.tv_off_rounded,
        title: context.l10n.netCastNoTv,
        message: context.l10n.netCastNoTvMessage,
        action: FilledButton.tonal(onPressed: _discover, child: Text(context.l10n.netSearchAgain)),
      );
    }
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(baseName(widget.path), style: Theme.of(context).textTheme.titleMedium),
        ),
        for (final r in list)
          ListTile(
            leading: IconBadge(Icons.tv_rounded, toolColor('cast')),
            title: Text(r.name),
            subtitle: Text(r.host),
            onTap: () => _cast(r),
          ),
      ],
    );
  }

  Widget _remote(DlnaControl ctl) {
    final max = _dur.inMilliseconds.toDouble();
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          LineIcon(Icons.cast_connected_rounded, size: 96, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text(baseName(widget.path), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (_sub case final sub?) ...[
            const SizedBox(height: 8),
            Text(
              '${context.l10n.netCastWithSubtitle(sub.name)}\n${context.l10n.netCastSubtitleHint}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (_trouble != null || _silent > 1) ...[
            const SizedBox(height: 12),
            Text(
              _trouble ?? context.l10n.netCastSilent,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          if (max > 0)
            Slider(
              value: _pos.inMilliseconds.clamp(0, max).toDouble(),
              max: max,
              onChanged: (v) => setState(() => _pos = Duration(milliseconds: v.round())),
              onChangeEnd: (v) => _act((c) => c.seek(Duration(milliseconds: v.round()))),
            ),
          Text('${formatClock(_pos)} / ${formatClock(_dur)}'),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: context.l10n.netBack10,
                icon: const LineIcon(Icons.replay_10_rounded),
                onPressed: () => _act((c) => c.seek(_pos - const Duration(seconds: 10))),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                iconSize: 40,
                tooltip: _playing ? context.l10n.netPause : context.l10n.netPlay,
                icon: LineIcon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                onPressed: () => _act((c) => _playing ? c.pause() : c.play()),
              ),
              const SizedBox(width: 12),
              IconButton(
                tooltip: context.l10n.netForward30,
                icon: const LineIcon(Icons.forward_30_rounded),
                onPressed: () => _act((c) => c.seek(_pos + const Duration(seconds: 30))),
              ),
            ],
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _stop,
            icon: const LineIcon(Icons.stop_rounded),
            label: Text(context.l10n.netStopCasting),
          ),
        ],
      ),
    );
  }
}
