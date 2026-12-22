import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';
import 'media_player.dart';
import 'now_playing.dart';

/// Põe o mini player embaixo de todas as telas enquanto uma música toca.
/// Some quando a tela do player ou de vídeo está aberta, e com o teclado aberto.
class MiniPlayerHost extends StatelessWidget {
  const MiniPlayerHost({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final np = NowPlaying.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([np, np.covers]),
      builder: (context, _) {
        final media = MediaQuery.of(context);
        final show = np.active && np.covers.value <= 0 && media.viewInsets.bottom == 0;
        // Estrutura fixa: trocar os widgets em volta de [child] recriaria o navegador e fecharia as telas.
        return Column(
          children: [
            // O rodapé do sistema fica por conta do mini player, não das telas acima dele.
            Expanded(
              child: MediaQuery.removePadding(context: context, removeBottom: show, child: child),
            ),
            if (show) const _MiniPlayer(),
          ],
        );
      },
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer();

  @override
  Widget build(BuildContext context) {
    final np = NowPlaying.instance;
    final v = np.ctrl!.value;
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final total = v.duration.inMilliseconds;
    return Material(
      color: scheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: InkWell(
          onTap: () => appNavigator.currentState?.push(MaterialPageRoute<void>(builder: (_) => const MediaPlayer())),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: total <= 0 ? 0 : (v.position.inMilliseconds / total).clamp(0, 1),
                minHeight: 2,
              ),
              SizedBox(
                height: 56,
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: np.art != null
                          ? Image.memory(np.art!, width: 40, height: 40, fit: BoxFit.cover, gaplessPlayback: true)
                          : SizedBox.square(
                              dimension: 40,
                              child: LineIcon(Icons.music_note_rounded, color: scheme.primary),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            np.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (np.subtitle case final sub?)
                            Text(
                              sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ),
                    // Sem `tooltip`: esta barra fica fora do navegador, onde não há Overlay para a dica aparecer.
                    IconButton(
                      icon: LineIcon(
                        v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        semanticLabel: v.isPlaying ? l.viewerPause : l.viewerPlay,
                      ),
                      onPressed: np.toggle,
                    ),
                    if (np.queue!.nextIndex() != null)
                      IconButton(
                        icon: LineIcon(Icons.skip_next_rounded, semanticLabel: l.viewerNextTrack),
                        onPressed: np.next,
                      ),
                    IconButton(
                      icon: LineIcon(Icons.close_rounded, semanticLabel: l.viewerStopMusic),
                      onPressed: np.stop,
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
