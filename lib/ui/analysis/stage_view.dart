import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/jobs.dart';
import '../../l10n/l10n.dart';

/// Parte da barra que cabe à 1ª de duas etapas: ela lê pouco de cada arquivo, a 2ª lê tudo.
const _firstStage = .3;

/// De 0 a 1 para a análise inteira: nunca volta para trás ao trocar de etapa.
double overallProgress(StageProgress p) {
  final here = p.total <= 0 ? 1.0 : (p.done / p.total).clamp(0.0, 1.0);
  if (p.stages < 2) return here;
  return p.stage == 1 ? here * _firstStage : _firstStage + here * (1 - _firstStage);
}

/// Andamento de uma análise demorada: porcentagem, etapa, quanto já foi e quanto falta.
class StageView extends StatefulWidget {
  const StageView({super.key, required this.progress, this.similar = false});
  final StageProgress progress;
  final bool similar;

  @override
  State<StageView> createState() => _StageViewState();
}

class _StageViewState extends State<StageView> {
  final _clock = Stopwatch()..start();
  late int _from = widget.progress.done; // o que já estava pronto não conta para a velocidade

  @override
  void didUpdateWidget(StageView old) {
    super.didUpdateWidget(old);
    if (old.progress.stage != widget.progress.stage) {
      _clock.reset();
      _from = widget.progress.done;
    }
  }

  /// Tempo que falta nesta etapa; null = cedo demais para saber.
  String? _left() {
    final p = widget.progress, done = p.done - _from;
    if (_clock.elapsed < const Duration(seconds: 3) || done <= 0 || p.done >= p.total) return null;
    final seconds = (_clock.elapsedMilliseconds * (p.total - p.done) / done / 1000).ceil();
    final l = context.l10n;
    return seconds < 60 ? l.analysisTimeLeftSeconds(seconds) : l.analysisTimeLeftMinutes((seconds / 60).round());
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.progress, l = context.l10n, theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final value = overallProgress(p);
    final what = widget.similar
        ? l.analysisStagePhotos
        : p.stage == 1
        ? l.analysisStageEdges
        : l.analysisStageContent;
    final amount = p.bytes
        ? l.analysisDoneOf(formatBytes(p.done), formatBytes(p.total))
        : l.analysisDoneOf('${p.done}', l.nItems(p.total));
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${(value * 100).floor()}%', style: theme.textTheme.displayMedium),
            const SizedBox(height: 16),
            SizedBox(width: 240, child: LinearProgressIndicator(value: value)),
            const SizedBox(height: 20),
            Text(what, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              [if (p.stages > 1) l.analysisStageOf(p.stage, p.stages), amount, ?_left()].join(' · '),
              style: muted,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Text(l.analysisLeaveHint, style: muted, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
