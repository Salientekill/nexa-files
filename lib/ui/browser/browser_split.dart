import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'browser_controller.dart';
import 'browser_widgets.dart';
import 'entry_actions.dart';

/// Menor largura em que os dois painéis ainda são confortáveis: 340 para cada um.
const splitMinWidth = 680.0;

/// O que está sendo arrastado de um painel para o outro.
class DraggedEntries {
  const DraggedEntries(this.from, this.paths);
  final BrowserTab from;
  final List<String> paths;
}

/// Há algo sendo arrastado: a barra de ações sai da frente do aviso de onde vai cair.
final _dragging = ValueNotifier(false);

/// Por que [paths] não podem ir para [target]; null = podem.
String? cannotGoTo(List<String> paths, String target) {
  if (paths.any((p) => isWithin(p, target))) return currentL10n.browserPutIntoItself;
  if (paths.every((p) => parentOf(p) == target)) return currentL10n.browserAlreadyHere;
  return null;
}

/// No mesmo armazenamento, arrastar move; de um para outro, copia: como no Explorador, e tirar o cartão no meio não
/// deixa o arquivo sem original.
bool dragMoves(List<String> paths, String target) {
  final to = AppState.instance.volumeOf(target)?.path;
  return to != null && paths.every((p) => AppState.instance.volumeOf(p)?.path == to);
}

/// Copia ou move para a pasta do outro painel.
Future<void> sendAcross(
  BuildContext context,
  BrowserTab from,
  List<String> paths,
  String target, {
  required bool move,
}) async {
  if (cannotGoTo(paths, target) case final why?) return showSnack(context, why);
  if (!await transferFlow(context, paths, target, move: move)) return;
  from.selected.removeAll(paths);
  BrowserController.instance.changed();
}

/// Os dois lados, a barra de ações sobre eles e o botão que os troca.
class SplitView extends StatelessWidget {
  const SplitView({super.key, required this.pane});
  final Widget Function(BrowserTab tab, {required bool left}) pane;

  @override
  Widget build(BuildContext context) {
    final ctrl = BrowserController.instance, scheme = Theme.of(context).colorScheme;
    final (left, right) = ctrl.sides!;
    Widget frame(BrowserTab t, {required bool left}) {
      final active = identical(t, ctrl.tab);
      return Expanded(
        child: Listener(
          // Antes do toque agir: o que vier depois já vale para este lado.
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => ctrl.focus(t),
          child: Container(
            margin: EdgeInsets.fromLTRB(left ? 10 : 5, 2, left ? 5 : 10, 8),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: active ? scheme.primary : scheme.outlineVariant, width: active ? 2 : 1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: pane(t, left: left),
            ),
          ),
        ),
      );
    }

    final selecting = ctrl.tab.selected.isNotEmpty;
    return Padding(
      // A barra flutuante do app fica embaixo dos painéis, e não por cima deles.
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Row(children: [frame(left, left: true), frame(right, left: false)]),
            Material(
              color: scheme.surfaceContainerHigh,
              shape: CircleBorder(side: BorderSide(color: scheme.outlineVariant)),
              // Pequeno: maior, cobriria os três pontinhos da lista da esquerda.
              child: IconButton(
                tooltip: context.l10n.splitSwap,
                constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                style: IconButton.styleFrom(padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                icon: LineIcon(Icons.swap_horiz_rounded, size: 18, color: scheme.primary),
                onPressed: ctrl.swapSides,
              ),
            ),
            if (selecting)
              Positioned(
                left: 16,
                right: 16,
                bottom: 20,
                child: ValueListenableBuilder(
                  valueListenable: _dragging,
                  builder: (_, dragging, bar) => dragging ? const SizedBox.shrink() : bar!,
                  child: Center(child: _SplitActions(ctrl)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SplitActions extends StatelessWidget {
  const _SplitActions(this.ctrl);
  final BrowserController ctrl;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    final from = ctrl.tab, paths = [for (final e in from.selectedEntries) e.path];
    // Agir tira esta barra da tela; o contexto do Navigator continua valendo.
    final outer = Navigator.of(context).context;
    void go({required bool move}) => sendAcross(outer, from, paths, ctrl.side!.path, move: move);
    Widget button(IconData icon, String label, VoidCallback onTap, {bool main = false, Color? color}) => FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: const StadiumBorder(),
        backgroundColor: main ? null : Colors.transparent,
        foregroundColor: main ? null : color ?? scheme.onSurface,
      ),
      onPressed: onTap,
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [LineIcon(icon, size: 19), Text(label)]),
    );
    return Material(
      color: scheme.surfaceContainerHigh,
      elevation: 6,
      shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(6),
        // Com letra grande ou no celular deitado, a barra rola em vez de estourar.
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              button(Icons.copy_rounded, l.splitCopy, () => go(move: false), main: true),
              button(Icons.drive_file_move_rounded, l.splitMove, () => go(move: true)),
              button(Icons.delete_outline_rounded, l.delete, () => deleteFlow(outer, paths), color: scheme.error),
              button(
                Icons.more_horiz_rounded,
                l.browserMore,
                () => SelectionActions(controller: ctrl).showMore(context, basics: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Recebe o que vem do outro painel, dizendo antes de soltar se vai mover ou copiar.
class SplitDropArea extends StatelessWidget {
  const SplitDropArea({super.key, required this.tab, required this.child});
  final BrowserTab tab;
  final Widget child;

  @override
  Widget build(BuildContext context) => DragTarget<DraggedEntries>(
    onWillAcceptWithDetails: (d) => !identical(d.data.from, tab),
    onAcceptWithDetails: (d) =>
        sendAcross(context, d.data.from, d.data.paths, tab.path, move: dragMoves(d.data.paths, tab.path)),
    builder: (context, over, _) {
      final drag = over.firstOrNull;
      return Stack(
        children: [
          Positioned.fill(child: child),
          if (drag != null) Positioned(left: 14, right: 14, bottom: 14, child: _hint(context, drag.paths)),
        ],
      );
    },
  );

  Widget _hint(BuildContext context, List<String> paths) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme, why = cannotGoTo(paths, tab.path);
    final name = AppState.instance.displayName(tab.path), color = why == null ? scheme.primary : scheme.error;
    return IgnorePointer(
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh.withValues(alpha: .95),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color, width: 2),
        ),
        child: Text(
          why ?? (dragMoves(paths, tab.path) ? l.splitDropMove(name) : l.splitDropCopy(name)),
          textAlign: TextAlign.center,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// Um item já marcado: segurar (ou, com o mouse, puxar) leva tudo o que está marcado para o outro painel.
class SplitDraggable extends StatelessWidget {
  const SplitDraggable({super.key, required this.tab, required this.mouse, required this.child});
  final BrowserTab tab;
  final bool mouse;
  final Widget child;

  static void _start() => _dragging.value = true;
  static void _end(DraggableDetails _) => _dragging.value = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = DraggedEntries(tab, [for (final e in tab.selectedEntries) e.path]);
    final feedback = Material(
      color: scheme.surfaceContainerHigh,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.primary),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            LineIcon(Icons.copy_rounded, size: 20, color: scheme.onSurface),
            Text(
              context.l10n.nItems(data.paths.length),
              style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ],
        ),
      ),
    );
    return mouse
        ? Draggable(
            data: data,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            onDragStarted: _start,
            onDragEnd: _end,
            feedback: feedback,
            child: child,
          )
        : LongPressDraggable(
            data: data,
            // Antes do toque longo da linha, que marca arrastando.
            delay: const Duration(milliseconds: 350),
            dragAnchorStrategy: pointerDragAnchorStrategy,
            onDragStarted: _start,
            onDragEnd: _end,
            feedback: feedback,
            child: child,
          );
  }
}
