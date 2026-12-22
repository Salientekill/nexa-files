import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../l10n/l10n.dart';
import 'browser/browser_controller.dart';
import 'browser/windows_page.dart';
import 'shell.dart';
import 'widgets/line_icon.dart';

/// Abas como as de um navegador: Início, sempre a primeira e sem fechar, e uma por janela aberta. Fica parada no
/// topo enquanto as telas deslizam embaixo.
class TabStrip extends StatefulWidget {
  const TabStrip({super.key});

  @override
  State<TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<TabStrip> {
  final _active = GlobalKey();
  final _ctrl = BrowserController.instance;
  Object? _shown;

  /// A aba aberta nunca fica escondida fora da faixa.
  void _reveal(Object active) {
    if (_shown == active) return;
    _shown = active;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tab = _active.currentContext;
      if (tab == null || !tab.mounted) return;
      Scrollable.ensureVisible(
        tab,
        alignment: .5,
        duration: MediaQuery.disableAnimationsOf(tab) ? Duration.zero : const Duration(milliseconds: 220),
      );
    });
  }

  void _close(int i) {
    _ctrl.closeTab(i);
    if (_ctrl.tabs.isEmpty && Nav.instance.value == Nav.files) Nav.instance.value = Nav.home;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_ctrl, Nav.instance, AppState.instance]),
    builder: (context, _) {
      final l10n = context.l10n;
      final onFiles = Nav.instance.value == Nav.files;
      _reveal(onFiles ? _ctrl.tab : Nav.home);
      // Altura fixa: com letra muito grande o nome da aba sairia cortado.
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(left: 12),
                  child: Row(
                    children: [
                      _Tab(
                        key: onFiles ? null : _active,
                        home: true,
                        label: l10n.uiTabHome,
                        active: !onFiles,
                        onTap: () => Nav.instance.value = Nav.home,
                      ),
                      for (final (i, t) in _ctrl.tabs.indexed)
                        _Tab(
                          key: onFiles && i == _ctrl.index ? _active : ObjectKey(t),
                          label: _ctrl.labelOf(t),
                          active: onFiles && i == _ctrl.index,
                          onTap: () {
                            _ctrl.switchTab(i);
                            Nav.instance.value = Nav.files;
                          },
                          onClose: () => _close(i),
                        ),
                    ],
                  ),
                ),
              ),
              _WindowCount(_ctrl.tabs.length),
              const SizedBox(width: 3),
            ],
          ),
        ),
      );
    },
  );
}

/// Quantas janelas estão abertas; tocar mostra todas.
class _WindowCount extends StatelessWidget {
  const _WindowCount(this.count);
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: context.l10n.browserWindows,
      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WindowsPage())),
      icon: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: scheme.outlineVariant, width: 1.5),
        ),
        child: Text(
          '$count',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: scheme.onSurface.withValues(alpha: .87)),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.home = false,
    this.onClose,
  });
  final String label;
  final bool active;
  final bool home;
  final VoidCallback onTap;
  final VoidCallback? onClose; // null = aba fixa

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = active ? scheme.onSurface : scheme.onSurfaceVariant;
    // O chip tem 32 de altura; o toque pega a altura toda da faixa.
    Widget touch({required VoidCallback onTap, required Widget child}) => InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      child: SizedBox(height: 48, child: Center(widthFactor: 1, child: child)),
    );
    final text = TextStyle(fontSize: 12.5, color: fg, fontWeight: active ? FontWeight.w600 : FontWeight.w400);
    return Stack(
      children: [
        Positioned.fill(
          top: 8,
          bottom: 8,
          right: 6,
          child: CustomPaint(
            painter: _ChipPainter(
              active ? scheme.secondaryContainer : scheme.surfaceContainerHigh,
              active ? scheme.primary : null,
            ),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: Row(
            children: [
              Semantics(
                selected: active,
                button: true,
                child: touch(
                  onTap: onTap,
                  child: Padding(
                    padding: EdgeInsets.only(left: 11, right: onClose == null ? 17 : 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (home) ...[
                          LineIcon(Icons.home_rounded, size: 14, stroke: 2, color: active ? scheme.primary : fg),
                          const SizedBox(width: 6),
                        ],
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 110),
                          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: text),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (onClose case final close?)
                Tooltip(
                  message: context.l10n.browserCloseWindow,
                  child: touch(
                    onTap: close,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8, right: 17),
                      child: ExcludeSemantics(child: Text('×', style: text)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Fundo do chip e, na aba aberta, a linha de 2 que acompanha a curva dos cantos de baixo.
class _ChipPainter extends CustomPainter {
  _ChipPainter(this.fill, this.line);
  final Color fill;
  final Color? line;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)));
    canvas.drawPath(shape, Paint()..color = fill);
    if (line case final c?) {
      canvas.drawPath(
        Path.combine(PathOperation.difference, shape, shape.shift(const Offset(0, -2))),
        Paint()..color = c,
      );
    }
  }

  @override
  bool shouldRepaint(_ChipPainter old) => old.fill != fill || old.line != line;
}
