import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'widgets/line_icon.dart';

/// Espaço no fim das listas das abas: passa da barra flutuante e, com [extra], do que mais flutuar sobre a tela.
double pageEnd(BuildContext context, {double extra = 24}) => MediaQuery.paddingOf(context).bottom + extra;

/// Barra de baixo em cápsula flutuante; só a aba aberta mostra o nome. O toque vale na largura toda de cada aba.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({super.key, required this.index, required this.items, required this.onTap});
  final int index;
  final List<(IconData, String)> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FloatingBar(children: [for (final (i, (icon, label)) in items.indexed) _item(scheme, i, icon, label)]);
  }

  Widget _item(ColorScheme scheme, int i, IconData icon, String label) {
    final on = i == index;
    return Flexible(
      // A aberta ocupa o que o nome pede; as outras dividem o resto por igual, sem vão entre elas.
      flex: on ? 0 : 1,
      fit: on ? FlexFit.loose : FlexFit.tight,
      child: Semantics(
        selected: on,
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: () => onTap(i),
        child: Tooltip(
          message: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => onTap(i),
            child: Center(
              widthFactor: on ? 1 : null,
              child: on
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            LineIcon(icon, size: 20, color: scheme.onSecondaryContainer),
                            const SizedBox(width: 6),
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSecondaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : LineIcon(icon, size: 22, color: scheme.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
  }
}

/// A cápsula de baixo: abas do app ou ações da seleção, sempre no mesmo lugar e do mesmo tamanho.
class FloatingBar extends StatelessWidget {
  const FloatingBar({super.key, required this.children});
  final List<Widget> children;

  /// Quanto ela ocupa além do rodapé do sistema.
  static double extentOf(BuildContext context) => NexaStyle.from(context).fixedBar ? 58 : 70;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
    if (NexaStyle.from(context).fixedBar) {
      return Material(
        color: dark ? scheme.surfaceContainer : scheme.surfaceContainerLowest,
        shape: Border(top: BorderSide(color: scheme.outlineVariant)),
        child: SafeArea(
          top: false,
          child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: SizedBox(height: 58, child: row)),
        ),
      );
    }
    final bar = SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3, // altura fixa
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? .5 : .14),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            color: dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLowest,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            child: SizedBox(height: 58, child: row),
          ),
        ),
      ),
    );
    // A lista some aos poucos atrás da barra; sem isto, sobrava texto cortado entre ela e a linha dos gestos.
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [bg.withValues(alpha: 0), bg],
                  stops: const [0, .7],
                ),
              ),
            ),
          ),
        ),
        bar,
      ],
    );
  }
}
