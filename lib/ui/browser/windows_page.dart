import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import '../shell.dart';
import 'browser_controller.dart';

/// "Janelas" (como no ES): todas as abas do navegador em grade, com prévia do conteúdo.
class WindowsPage extends StatelessWidget {
  const WindowsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = BrowserController.instance;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.browserWindowsCount(ctrl.tabs.length)),
          actions: [
            if (ctrl.tabs.length > 1)
              TextButton(onPressed: ctrl.closeOthers, child: Text(context.l10n.browserCloseOthers)),
            ListenableBuilder(
              listenable: AppState.instance,
              builder: (context, _) {
                final app = AppState.instance;
                final fixed = app.defaultTabs.isNotEmpty;
                return PopupMenuButton<bool>(
                  tooltip: context.l10n.browserStartupWindows,
                  onSelected: (keep) {
                    app.setDefaultTabs(keep ? [for (final t in ctrl.tabs) t.path] : const []);
                    showSnack(
                      context,
                      keep ? context.l10n.browserStartupKeepSnack : context.l10n.browserStartupLastSnack,
                    );
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: true, child: Text(context.l10n.browserStartupKeep)),
                    if (fixed) PopupMenuItem(value: false, child: Text(context.l10n.browserStartupLast)),
                  ],
                );
              },
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            ctrl.open(AppState.instance.startDir, newTab: true);
            Nav.instance.value = Nav.files;
            Navigator.pop(context);
          },
          icon: const LineIcon(Icons.add_rounded, size: 22),
          label: Text(context.l10n.browserNewWindow),
        ),
        body: GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 260,
            mainAxisExtent: 200,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: ctrl.tabs.length,
          itemBuilder: (_, i) => _Window(index: i),
        ),
      ),
    );
  }
}

class _Window extends StatelessWidget {
  const _Window({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    final ctrl = BrowserController.instance;
    final tab = ctrl.tabs[index];
    final scheme = Theme.of(context).colorScheme;
    final active = index == ctrl.index;
    final preview = tab.entries.take(6).toList();
    return Card(
      // A aberta ganha só o contorno azul; o cartão é igual aos outros.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: active ? scheme.primary : scheme.outlineVariant, width: active ? 1.5 : 1),
      ),
      child: InkWell(
        onTap: () {
          ctrl.switchTab(index);
          Nav.instance.value = Nav.files;
          Navigator.pop(context);
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      ctrl.labelOf(tab),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.browserCloseWindow,
                    visualDensity: VisualDensity.compact,
                    icon: LineIcon(Icons.close_rounded, size: 18, color: scheme.onSurfaceVariant),
                    onPressed: () {
                      ctrl.closeTab(index);
                      if (ctrl.tabs.isNotEmpty) return;
                      // Fechou a última: volta ao Início, como na barra de abas.
                      if (Nav.instance.value == Nav.files) Nav.instance.value = Nav.home;
                      Navigator.pop(context);
                    },
                  ),
                ],
              ),
              Text(
                AppState.instance.friendlyPath(tab.path),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: preview.isEmpty
                    ? Center(child: LineIcon(Icons.folder_rounded, color: scheme.outline))
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [for (final e in preview) FileIcon(path: e.path, isDir: e.isDir, size: 36)],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
