import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import 'problems.dart';
import '../widgets/line_icon.dart';

/// Bolinha na margem das linhas com problema (vermelha se há erro, cinza se só dica); tocar mostra a mensagem.
class ProblemDots extends StatelessWidget {
  const ProblemDots({super.key, required this.problems, required this.notifier});
  final List<Problem> problems;
  final CodeIndicatorValueNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final errors = <int, bool>{};
    for (final p in problems) {
      errors[p.line] = (errors[p.line] ?? false) || !p.hint;
    }
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) {
        final para = notifier.value?.paragraphs.where(
          (p) => d.localPosition.dy >= p.top && d.localPosition.dy < p.bottom,
        );
        if (para == null || para.isEmpty) return;
        final msgs = [
          for (final p in problems)
            if (p.line == para.first.index) p.message,
        ];
        if (msgs.isNotEmpty) showSnack(context, msgs.join('\n'));
      },
      child: SizedBox(
        width: 14,
        height: double.infinity,
        child: CustomPaint(painter: _DotsPainter(errors, notifier, scheme.error, scheme.outline)),
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.lines, this.notifier, this.error, this.hint) : super(repaint: notifier);
  final Map<int, bool> lines; // linha -> tem erro (senão só dica)
  final CodeIndicatorValueNotifier notifier;
  final Color error, hint;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in notifier.value?.paragraphs ?? const <CodeLineRenderParagraph>[]) {
      final isError = lines[p.index];
      if (isError == null) continue;
      final dot = Paint()..color = isError ? error : hint;
      canvas.drawCircle(Offset(size.width / 2, p.top + p.preferredLineHeight / 2), 4.5, dot);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) =>
      old.lines != lines || old.error != error || old.hint != hint || old.notifier != notifier;
}

/// Lista de problemas (o painel "Problemas" do Acode); tocar num item leva até ele.
Future<void> showProblemsSheet(BuildContext context, List<Problem> problems, ValueChanged<Problem> onPick) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          SectionHeader('${ctx.l10n.editorProblems} (${problems.length})'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(ctx.l10n.editorProblemsHint, style: Theme.of(ctx).textTheme.bodySmall),
          ),
          for (final p in problems)
            ListTile(
              leading: p.hint
                  ? LineIcon(Icons.lightbulb_outline_rounded, color: Theme.of(ctx).colorScheme.outline)
                  : LineIcon(Icons.error_rounded, color: Theme.of(ctx).colorScheme.error),
              title: Text(p.message),
              subtitle: Text('${p.line + 1}:${p.col + 1}'),
              onTap: () {
                Navigator.pop(ctx);
                onPick(p);
              },
            ),
        ],
      ),
    ),
  );
}
