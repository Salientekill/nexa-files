import 'package:material_ui/material_ui.dart';

import '../shell.dart';
import 'line_icon.dart';

/// ☰ das abas: abre o menu lateral.
class MenuButton extends StatelessWidget {
  const MenuButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
    icon: const LineIcon(Icons.menu_rounded, size: 22),
    onPressed: () => Shell.scaffoldKey.currentState?.openDrawer(),
  );
}
