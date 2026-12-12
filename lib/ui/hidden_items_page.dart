import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/fs.dart';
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
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Itens ocultos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                Text(
                  'Só somem da lista do Nexa. Não é proteção: para isso use o Cofre.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          body: paths.isEmpty
              ? const EmptyState(
                  icon: Icons.visibility_rounded,
                  title: 'Nenhum item oculto',
                  message: 'Use "Ocultar da lista" no menu de um arquivo ou pasta.',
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
                        tooltip: 'Opções',
                        onSelected: (v) => v == 'show' ? _unhide(context, p) : _openLocation(context, p),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'show', child: Text('Mostrar de novo')),
                          PopupMenuItem(value: 'open', child: Text('Abrir local')),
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
    showSnack(context, '"${baseName(path)}" voltou para a lista');
  }

  void _openLocation(BuildContext context, String path) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    Nav.instance.openFolder(parentOf(path));
  }
}
