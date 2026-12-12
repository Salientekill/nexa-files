import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../analysis/items_page.dart';
import '../browser/entry_actions.dart' show openBookmark;
import '../shell.dart';
import '../widgets/common.dart';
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
      for (final (dir, icon, color) in [
        ('Download', Icons.download_rounded, const Color(0xFF5B6BE8)),
        (Platform.isWindows ? 'Pictures' : 'DCIM', Icons.photo_camera_rounded, const Color(0xFFEB6834)),
        ('Documents', Icons.article_rounded, const Color(0xFF2A78D6)),
      ])
        if (Directory(joinPath(primaryRoot(), dir)).existsSync()) (joinPath(primaryRoot(), dir), icon, color),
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
            leading: IconBadge(
              v.removable ? Icons.sd_card_rounded : Icons.smartphone_rounded,
              v.removable ? const Color(0xFFEF6C00) : const Color(0xFF3D8BFD),
              size: 32,
            ),
            title: Text(v.label),
            onTap: () => go(() => Nav.instance.openFolder(v.path)),
          ),
        for (final (path, icon, color) in folders)
          ListTile(
            leading: IconBadge(icon, color, size: 32),
            title: Text(app.displayName(path)),
            onTap: () => go(() => Nav.instance.openFolder(path)),
          ),
        if (app.bookmarks.isNotEmpty) ...[
          header('Favoritos'),
          for (final b in app.bookmarks)
            ListTile(
              leading: const IconBadge(Icons.star_rounded, Color(0xFFF2A900), size: 32),
              title: Text(app.displayName(b), maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => go(() => openBookmark(outer, b)),
            ),
        ],
        header('Biblioteca'),
        for (final k in [FileKind.image, FileKind.video, FileKind.audio, FileKind.document, FileKind.archive])
          ListTile(
            leading: IconBadge(k.icon, k.accent, size: 32),
            title: Text(k.label),
            onTap: () =>
                go(() => Navigator.of(outer).push(MaterialPageRoute(builder: (_) => ItemsPage.kind(primaryRoot(), k)))),
          ),
        header('Rede'),
        ListTile(
          leading: const IconBadge(Icons.lan_rounded, Color(0xFF0277BD), size: 32),
          title: const Text('Servidores (SFTP, WebDAV, SMB, FTP)'),
          onTap: () => go(() => Nav.instance.value = Nav.network),
        ),
        header('Ferramentas'),
        for (final t in homeTools())
          ListTile(
            leading: IconBadge(t.icon, t.color, size: 32),
            title: Text(t.label),
            onTap: () => go(() => t.open(outer)),
          ),
        ListTile(
          leading: IconBadge(Icons.widgets_rounded, scheme.outline, size: 32),
          title: const Text('Caixa de ferramentas'),
          onTap: () => go(() => Navigator.of(outer).push(MaterialPageRoute(builder: (_) => const AllToolsPage()))),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
