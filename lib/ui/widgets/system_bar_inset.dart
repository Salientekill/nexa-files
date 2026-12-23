import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Acima disto é a barra de 2 ou 3 botões (48 dp); a linha dos gestos tem no máximo uns 32.
const _buttonsMin = 36.0;

/// O Android desenha o app por baixo da barra de navegação. Com gestos é só uma linha fina; com botões ela cobria
/// o fim das listas. Aqui o app inteiro termina antes dos botões, para cada tela não precisar lembrar disso.
class SystemBarInset extends StatelessWidget {
  const SystemBarInset({super.key, required this.child});
  final Widget child;

  static EdgeInsets _buttons(EdgeInsets bars) {
    if (bars.bottom > _buttonsMin) return EdgeInsets.only(bottom: bars.bottom);
    // Deitado, os botões vão para o lado. Sem barra de status é tela cheia (player): ali só há o recorte da câmera.
    if (bars.top == 0) return EdgeInsets.zero;
    double side(double v) => v > _buttonsMin ? v : 0;
    return EdgeInsets.only(left: side(bars.left), right: side(bars.right));
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    final inset = _buttons(media.viewPadding);
    EdgeInsets without(EdgeInsets e) => EdgeInsets.fromLTRB(
      math.max(0, e.left - inset.left),
      e.top,
      math.max(0, e.right - inset.right),
      math.max(0, e.bottom - inset.bottom),
    );
    final icons = theme.brightness == Brightness.dark ? Brightness.light : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Segue o tema do app, não o do sistema: app escuro em sistema claro ganhava uma faixa cinza-clara.
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarIconBrightness: icons,
        // Sem isto valia o da última tela que mudou: depois da câmera (preta), o tema claro ficava com ícones brancos.
        statusBarIconBrightness: icons,
      ),
      child: ColoredBox(
        color: theme.scaffoldBackgroundColor,
        child: Padding(
          padding: inset,
          child: MediaQuery(
            data: media.copyWith(
              size: inset.deflateSize(media.size),
              padding: without(media.padding),
              viewPadding: without(media.viewPadding),
              viewInsets: without(media.viewInsets),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
