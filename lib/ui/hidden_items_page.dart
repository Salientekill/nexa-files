import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'browser/browser_controller.dart';
import 'shell.dart';
import 'widgets/common.dart';

/// "Itens ocultos" (ES Hide list): o que foi escondido do navegador com "Ocultar da lista".
class HiddenItemsPage extends StatelessWidget {
  const HiddenItemsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final paths = app.hiddenPaths;
        final scheme = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.settingsHiddenItems,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                Text(context.l10n.uiHiddenNotice, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
          body: paths.isEmpty
              ? EmptyState(
                  icon: Icons.visibility_rounded,
                  title: context.l10n.uiHiddenEmpty,
                  message: context.l10n.uiHiddenEmptyHint,
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: paths.length,
                  itemBuilder: (_, i) {
                    final p = paths[i];
                    return ListTile(
                      leading: FileIcon(path: p, isDir: FileSystemEntity.isDirectorySync(p)),
                      title: Text(baseName(p), maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        app.friendlyPath(parentOf(p)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                      trailing: PopupMenuButton<String>(
                        tooltip: context.l10n.uiOptions,
                        onSelected: (v) => v == 'show' ? _unhide(context, p) : _openLocation(context, p),
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'show', child: Text(context.l10n.uiShowAgain)),
                          PopupMenuItem(value: 'open', child: Text(context.l10n.uiOpenLocation)),
                        ],
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  void _unhide(BuildContext context, String path) {
    AppState.instance.unhidePath(path);
    BrowserController.instance.refresh();
    showSnack(context, context.l10n.uiUnhidden(baseName(path)));
  }

  void _openLocation(BuildContext context, String path) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    Nav.instance.openFolder(parentOf(path));
  }
}
