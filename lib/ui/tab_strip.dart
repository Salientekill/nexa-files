import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../l10n/l10n.dart';
import 'browser/browser_controller.dart';
import 'browser/windows_page.dart';
import 'shell.dart';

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
                  padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                  child: Row(
                    children: [
                      _Tab(
                        key: onFiles ? null : _active,
                        icon: Icons.home_rounded,
                        label: l10n.uiTabHome,
                        active: !onFiles,
                        onTap: () => Nav.instance.value = Nav.home,
                      ),
                      for (final (i, t) in _ctrl.tabs.indexed)
                        _Tab(
                          key: onFiles && i == _ctrl.index ? _active : ObjectKey(t),
                          icon: t.icon,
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
              IconButton(
                tooltip: l10n.browserWindows,
                icon: const Icon(Icons.grid_view_rounded, size: 20),
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WindowsPage())),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.onClose,
  });
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onClose; // null = aba fixa

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = active ? scheme.onSecondaryContainer : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        selected: active,
        button: true,
        child: Material(
          color: active ? scheme.secondaryContainer : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Row(
              children: [
                const SizedBox(width: 12, height: 40),
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: fg, fontWeight: active ? FontWeight.w700 : FontWeight.w500),
                  ),
                ),
                if (onClose == null)
                  const SizedBox(width: 14)
                else
                  IconButton(
                    tooltip: context.l10n.browserCloseWindow,
                    constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.close_rounded, size: 16, color: fg),
                    onPressed: onClose,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
