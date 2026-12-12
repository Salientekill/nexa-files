import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../analysis/items_page.dart';
import '../shell.dart';
import 'hub_tools.dart';

/// Menu lateral (☰): locais, favoritos, biblioteca, rede e ferramentas.
class HomeDrawer extends StatelessWidget {
  const HomeDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final scheme = Theme.of(context).colorScheme;
    // O context da gaveta some quando ela fecha; o do Navigator continua válido para abrir telas.
    final outer = Navigator.of(context).context;
    void go(void Function() action) {
      Navigator.pop(context);
      action();
    }

    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(28, 16, 16, 6),
      child: Text(
        text,
        style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700, fontSize: 13),
      ),
    );
    final folders = [
      for (final (dir, icon) in [
        ('Download', Icons.download_rounded),
        (Platform.isWindows ? 'Pictures' : 'DCIM', Icons.photo_camera_rounded),
        ('Documents', Icons.article_rounded),
      ])
        if (Directory(joinPath(primaryRoot(), dir)).existsSync()) (joinPath(primaryRoot(), dir), icon),
    ];
    return NavigationDrawer(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 16, 8),
          child: Row(
            children: [
              Image.asset('assets/icon/icon.png', width: 40, height: 40),
              const SizedBox(width: 12),
              const Text('Nexa Files', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        header('Locais'),
        for (final v in app.volumes)
          ListTile(
            leading: Icon(v.removable ? Icons.sd_card_rounded : Icons.smartphone_rounded),
            title: Text(v.label),
            onTap: () => go(() => Nav.instance.openFolder(v.path)),
          ),
        for (final (path, icon) in folders)
          ListTile(
            leading: Icon(icon),
            title: Text(app.displayName(path)),
            onTap: () => go(() => Nav.instance.openFolder(path)),
          ),
        if (app.bookmarks.isNotEmpty) ...[
          header('Favoritos'),
          for (final b in app.bookmarks)
            ListTile(
              leading: const Icon(Icons.star_rounded),
              title: Text(app.displayName(b), maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => go(() => Nav.instance.openFolder(b)),
            ),
        ],
        header('Biblioteca'),
        for (final k in [FileKind.image, FileKind.video, FileKind.audio, FileKind.document, FileKind.archive])
          ListTile(
            leading: Icon(k.icon, color: k.color(Theme.of(context).brightness)),
            title: Text(k.label),
            onTap: () => go(
              () => Navigator.of(outer).push(MaterialPageRoute(builder: (_) => ItemsPage.kind(primaryRoot(), k))),
            ),
          ),
        header('Rede'),
        ListTile(
          leading: const Icon(Icons.lan_rounded),
          title: const Text('Servidores (SFTP, WebDAV, SMB, FTP)'),
          onTap: () => go(() => Nav.instance.value = Nav.network),
        ),
        header('Ferramentas'),
        for (final t in homeTools())
          ListTile(
            leading: Icon(t.icon, color: t.color),
            title: Text(t.label),
            onTap: () => go(() => t.open(outer)),
          ),
        ListTile(
          leading: const Icon(Icons.widgets_rounded),
          title: const Text('Caixa de ferramentas'),
          onTap: () => go(() => Navigator.of(outer).push(MaterialPageRoute(builder: (_) => const AllToolsPage()))),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
