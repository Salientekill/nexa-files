import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

String formatClock(Duration d) {
  final s = d.inSeconds.abs();
  String two(int v) => v.toString().padLeft(2, '0');
  final text = s >= 3600 ? '${s ~/ 3600}:${two(s % 3600 ~/ 60)}:${two(s % 60)}' : '${s ~/ 60}:${two(s % 60)}';
  return d.isNegative ? '-$text' : text;
}

/// Modos de tela do vídeo, na ordem em que o botão alterna.
enum VideoFit {
  fit('Ajustar', BoxFit.contain, Icons.fit_screen_rounded),
  crop('Preencher (cortar)', BoxFit.cover, Icons.crop_rounded),
  stretch('Esticar', BoxFit.fill, Icons.aspect_ratio_rounded);

  const VideoFit(this.label, this.box, this.icon);
  final String label;
  final BoxFit box;
  final IconData icon;

  VideoFit get next => VideoFit.values[(index + 1) % VideoFit.values.length];
}

const playbackSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 3.0];

/// Barras de controle sobre o vídeo (topo, centro, rodapé). Sem estado: tudo vem por parâmetro.
class VideoControls extends StatelessWidget {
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

  @override
  Widget build(BuildContext context) {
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
                  if (hasSubtitles)
                    IconButton(
                      tooltip: 'Áudio e legendas',
                      icon: Icon(subtitlesOn ? Icons.closed_caption_rounded : Icons.closed_caption_off_rounded),
                      onPressed: onSubtitles,
                    ),
                  PopupMenuButton<double>(
                    tooltip: 'Velocidade',
                    initialValue: speed,
                    onSelected: onSpeed,
                    itemBuilder: (_) => [for (final s in playbackSpeeds) PopupMenuItem(value: s, child: Text('${s}x'))],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('${speed}x', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  IconButton(tooltip: fit.label, icon: Icon(fit.icon), onPressed: onFit),
                  if (onEdit != null)
                    IconButton(tooltip: 'Editar vídeo', icon: const Icon(Icons.movie_edit), onPressed: onEdit),
                  IconButton(
                    tooltip: 'Girar tela',
                    icon: const Icon(Icons.screen_rotation_rounded),
                    onPressed: onRotate,
                  ),
                  IconButton(
                    tooltip: 'Janela flutuante',
                    icon: const Icon(Icons.picture_in_picture_alt_rounded),
                    onPressed: onPip,
                  ),
                  if (onMore != null)
                    IconButton(tooltip: 'Mais', icon: const Icon(Icons.more_vert_rounded), onPressed: onMore),
                ],
              ),
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    iconSize: 40,
                    tooltip: 'Vídeo anterior',
                    icon: const Icon(Icons.skip_previous_rounded),
                    onPressed: hasPrevious ? onPrevious : null,
                  ),
                  const SizedBox(width: 28),
                  IconButton.filled(
                    iconSize: 48,
                    style: IconButton.styleFrom(backgroundColor: Colors.white24),
                    tooltip: value.isPlaying ? 'Pausar' : 'Tocar',
                    icon: Icon(value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: fg),
                    onPressed: onPlayPause,
                  ),
                  const SizedBox(width: 28),
                  IconButton(
                    iconSize: 40,
                    tooltip: 'Próximo vídeo',
                    icon: const Icon(Icons.skip_next_rounded),
                    onPressed: hasNext ? onNext : null,
                  ),
                ],
              ),
            ),
            _Scrim(
              top: false,
              child: Row(
                children: [
                  IconButton(tooltip: 'Travar controles', icon: const Icon(Icons.lock_open_rounded), onPressed: onLock),
                  Text(formatClock(value.position)),
                  Expanded(
                    child: Slider(
                      value: value.position.inMilliseconds.clamp(0, max).toDouble(),
                      max: max <= 0 ? 1 : max,
                      onChanged: (ms) => onSeek(Duration(milliseconds: ms.round())),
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
