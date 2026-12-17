import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import 'problems.dart';

/// Bolinha vermelha na margem das linhas com problema; tocar mostra a mensagem.
class ProblemDots extends StatelessWidget {
  const ProblemDots({super.key, required this.problems, required this.notifier});
  final List<Problem> problems;
  final CodeIndicatorValueNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final lines = {for (final p in problems) p.line};
    final color = Theme.of(context).colorScheme.error;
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
        child: CustomPaint(painter: _DotsPainter(lines, notifier, color)),
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.lines, this.notifier, this.color) : super(repaint: notifier);
  final Set<int> lines;
  final CodeIndicatorValueNotifier notifier;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = color;
    for (final p in notifier.value?.paragraphs ?? const <CodeLineRenderParagraph>[]) {
      if (!lines.contains(p.index)) continue;
      canvas.drawCircle(Offset(size.width / 2, p.top + p.preferredLineHeight / 2), 4.5, dot);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.lines != lines || old.color != color || old.notifier != notifier;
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
              leading: Icon(Icons.error_rounded, color: Theme.of(ctx).colorScheme.error),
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
