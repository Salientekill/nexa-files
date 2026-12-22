import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';

String formatClock(Duration d) {
  final s = d.inSeconds.abs();
  String two(int v) => v.toString().padLeft(2, '0');
  final text = s >= 3600 ? '${s ~/ 3600}:${two(s % 3600 ~/ 60)}:${two(s % 60)}' : '${s ~/ 60}:${two(s % 60)}';
  return d.isNegative ? '-$text' : text;
}

/// Modos de tela do vídeo, na ordem em que o botão alterna.
enum VideoFit {
  fit(BoxFit.contain, Icons.fit_screen_rounded),
  crop(BoxFit.cover, Icons.crop_rounded),
  stretch(BoxFit.fill, Icons.aspect_ratio_rounded),
  r16x9(BoxFit.fill, Icons.crop_16_9_rounded, 16 / 9),
  r4x3(BoxFit.fill, Icons.crop_landscape_rounded, 4 / 3),
  r21x9(BoxFit.fill, Icons.panorama_wide_angle_rounded, 21 / 9),
  r1x1(BoxFit.fill, Icons.crop_square_rounded, 1);

  const VideoFit(this.box, this.icon, [this.ratio]);
  final BoxFit box;
  final IconData icon;

  /// Proporção forçada (a imagem é esticada para ela, como no MX Player); null nos modos livres.
  final double? ratio;

  String label(AppLocalizations l) => switch (this) {
    fit => l.viewerFitFit,
    crop => l.viewerFitCrop,
    stretch => l.viewerFitStretch,
    r16x9 => '16:9',
    r4x3 => '4:3',
    r21x9 => '21:9',
    r1x1 => '1:1',
  };

  VideoFit get next => VideoFit.values[(index + 1) % VideoFit.values.length];
}

const playbackSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 3.0];

/// Barras de controle sobre o vídeo (topo, centro, rodapé). Só o painel que desce tem estado próprio.
class VideoControls extends StatefulWidget {
  const VideoControls({
    super.key,
    required this.title,
    required this.value,
    required this.speed,
    required this.fit,
    required this.hasSubtitles,
    required this.subtitlesOn,
    required this.hasPrevious,
    required this.hasNext,
    required this.onPlayPause,
    required this.onSeek,
    required this.onPrevious,
    required this.onNext,
    required this.onSpeed,
    required this.onFit,
    required this.onSubtitles,
    required this.onRotate,
    required this.onPip,
    required this.onLock,
    this.onEdit,
    this.onMore,
    this.onPanel,
    this.previewFrame,
  });

  final String title;
  final VideoPlayerValue value;
  final double speed;
  final VideoFit fit;
  final bool hasSubtitles, subtitlesOn, hasPrevious, hasNext;
  final VoidCallback onPlayPause, onPrevious, onNext, onFit, onSubtitles, onRotate, onPip, onLock;
  final ValueChanged<Duration> onSeek;
  final ValueChanged<double> onSpeed;
  final VoidCallback? onEdit; // null em streams: só arquivos locais podem ser editados
  final VoidCallback? onMore; // menu com atraso de legenda/áudio, equalizador, timer, A-B…
  /// Quadro do vídeo num tempo, para a prévia ao arrastar a barra; null = sem prévia (streams, desktop).
  final Future<Uint8List?> Function(Duration at)? previewFrame;
  final ValueChanged<bool>? onPanel; // avisa a tela para não esconder os controles com o painel aberto

  @override
  State<VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends State<VideoControls> {
  bool _panel = false; // painel de botões aberto (desce da barra de cima)

  Duration? _dragAt; // tempo sob o dedo enquanto arrasta a barra
  Uint8List? _frame;
  bool _fetching = false;

  /// Um pedido por vez; ao terminar, pede de novo se o dedo já andou.
  Future<void> _fetchFrame() async {
    final get = widget.previewFrame, at = _dragAt;
    if (get == null || at == null || _fetching) return;
    _fetching = true;
    final f = await get(at);
    _fetching = false;
    if (!mounted || _dragAt == null) return;
    if (f != null) setState(() => _frame = f);
    if (_dragAt != at) unawaited(_fetchFrame());
  }

  void _setPanel(bool open) {
    setState(() => _panel = open);
    widget.onPanel?.call(open);
  }

  @override
  void dispose() {
    if (_panel) widget.onPanel?.call(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VideoControls(
      :title,
      :value,
      :speed,
      :fit,
      :hasSubtitles,
      :subtitlesOn,
      :hasPrevious,
      :hasNext,
      :onPlayPause,
      :onPrevious,
      :onNext,
      :onFit,
      :onSubtitles,
      :onRotate,
      :onPip,
      :onLock,
      :onSeek,
      :onSpeed,
      :onEdit,
      :onMore,
    ) = widget;
    final l = context.l10n;
    const fg = Colors.white;
    final max = value.duration.inMilliseconds.toDouble();
    return IconTheme(
      data: const IconThemeData(color: fg),
      child: DefaultTextStyle(
        style: const TextStyle(color: fg),
        child: Column(
          children: [
            _Scrim(
              top: true,
              child: Row(
                children: [
                  const BackButton(color: fg),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    tooltip: l.viewerOptions,
                    isSelected: _panel,
                    icon: AnimatedRotation(
                      turns: _panel ? .5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const LineIcon(Icons.expand_more_rounded, size: 30),
                    ),
                    onPressed: () => _setPanel(!_panel),
                  ),
                ],
              ),
            ),
            // Painel que desce por cima do vídeo: os botões se reorganizam em linhas, em pé ou deitado.
            Expanded(
              child: Stack(
                children: [
                  Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          iconSize: 40,
                          tooltip: context.l10n.viewerPrevVideo,
                          icon: const LineIcon(Icons.skip_previous_rounded),
                          onPressed: hasPrevious ? onPrevious : null,
                        ),
                        const SizedBox(width: 28),
                        IconButton.filled(
                          iconSize: 48,
                          style: IconButton.styleFrom(backgroundColor: Colors.white24),
                          tooltip: value.isPlaying ? context.l10n.viewerPause : context.l10n.viewerPlay,
                          icon: LineIcon(value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: fg),
                          onPressed: onPlayPause,
                        ),
                        const SizedBox(width: 28),
                        IconButton(
                          iconSize: 40,
                          tooltip: context.l10n.viewerNextVideo,
                          icon: const LineIcon(Icons.skip_next_rounded),
                          onPressed: hasNext ? onNext : null,
                        ),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: !_panel
                          ? const SizedBox(width: double.infinity)
                          : Container(
                              width: double.infinity,
                              margin: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(20)),
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                children: [
                                  if (hasSubtitles)
                                    _PanelButton(
                                      icon: subtitlesOn
                                          ? Icons.closed_caption_rounded
                                          : Icons.closed_caption_off_rounded,
                                      label: l.viewerAudioSubtitles,
                                      onTap: onSubtitles,
                                    ),
                                  PopupMenuButton<double>(
                                    tooltip: l.viewerSpeed,
                                    initialValue: speed,
                                    onSelected: onSpeed,
                                    itemBuilder: (_) => [
                                      for (final s in playbackSpeeds) PopupMenuItem(value: s, child: Text('${s}x')),
                                    ],
                                    child: _PanelButton(icon: Icons.speed_rounded, label: '${l.viewerSpeed} ${speed}x'),
                                  ),
                                  _PanelButton(icon: fit.icon, label: fit.label(l), onTap: onFit),
                                  _PanelButton(
                                    icon: Icons.screen_rotation_rounded,
                                    label: l.viewerRotateScreen,
                                    onTap: onRotate,
                                  ),
                                  _PanelButton(
                                    icon: Icons.picture_in_picture_alt_rounded,
                                    label: l.viewerPip,
                                    onTap: onPip,
                                  ),
                                  if (onEdit != null)
                                    _PanelButton(icon: Icons.movie_edit, label: l.viewerEditVideo, onTap: onEdit),
                                  if (onMore != null)
                                    _PanelButton(icon: Icons.more_horiz_rounded, label: l.viewerMore, onTap: onMore),
                                ],
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            _Scrim(
              top: false,
              child: Row(
                children: [
                  IconButton(
                    tooltip: context.l10n.viewerLockControls,
                    icon: const LineIcon(Icons.lock_open_rounded),
                    onPressed: onLock,
                  ),
                  Text(formatClock(value.position)),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Slider(
                            value: value.position.inMilliseconds.clamp(0, max).toDouble(),
                            max: max <= 0 ? 1 : max,
                            onChangeStart: (_) => _frame = null,
                            onChanged: (ms) {
                              final at = Duration(milliseconds: ms.round());
                              setState(() => _dragAt = at);
                              unawaited(_fetchFrame());
                              onSeek(at);
                            },
                            onChangeEnd: (_) => setState(() => _dragAt = null),
                          ),
                          if (_dragAt case final at? when widget.previewFrame != null)
                            Positioned(
                              bottom: 52,
                              // Segue o dedo, sem sair da barra nas pontas.
                              left: (box.maxWidth * (max <= 0 ? 0 : at.inMilliseconds / max) - _previewW / 2).clamp(
                                0,
                                (box.maxWidth - _previewW).clamp(0, double.infinity),
                              ),
                              child: _SeekPreview(frame: _frame, at: at),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Text(formatClock(value.duration)),
                  const SizedBox(width: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _previewW = 168.0;

/// Quadro e tempo mostrados acima da barra enquanto ela é arrastada.
class _SeekPreview extends StatelessWidget {
  const _SeekPreview({required this.frame, required this.at});
  final Uint8List? frame;
  final Duration at;

  @override
  Widget build(BuildContext context) => Container(
    width: _previewW,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(10)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (frame case final f?)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              f,
              width: _previewW,
              height: _previewW * 9 / 16,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(formatClock(at), style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
}

/// Faixa com degradê para os controles ficarem legíveis sobre qualquer vídeo.
class _Scrim extends StatelessWidget {
  const _Scrim({required this.top, required this.child});
  final bool top;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: top ? Alignment.topCenter : Alignment.bottomCenter,
        end: top ? Alignment.bottomCenter : Alignment.topCenter,
        colors: const [Colors.black87, Colors.transparent],
      ),
    ),
    child: SafeArea(
      top: top,
      bottom: !top,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6), child: child),
    ),
  );
}

/// Botão do painel: ícone com o nome embaixo, largura fixa para a grade ficar alinhada.
class _PanelButton extends StatelessWidget {
  const _PanelButton({required this.icon, required this.label, this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = SizedBox(
      width: 84,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LineIcon(icon, color: Colors.white),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
      ),
    );
    // Sem onTap: fica dentro de outro botão (velocidade), que trata o toque.
    return onTap == null ? body : InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: body);
  }
}
