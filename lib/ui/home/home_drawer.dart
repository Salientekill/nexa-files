import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../analysis/items_page.dart';
import '../browser/entry_actions.dart' show openBookmark;
import '../settings_page.dart';
import '../shell.dart';
import '../widgets/common.dart';
import 'hub_tools.dart';
import '../../l10n/l10n.dart';

/// Menu lateral (☰): locais, favoritos, biblioteca, rede e ferramentas, com as configurações fixas embaixo.
class HomeDrawer extends StatelessWidget {
  const HomeDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    // O context da gaveta some quando ela fecha; o do Navigator continua válido para abrir telas.
    final outer = Navigator.of(context).context;
    void go(void Function() action) {
      Navigator.pop(context);
      action();
    }

    final folders = [
      for (final (dir, icon, color) in [
        ('Download', Icons.download_rounded, const Color(0xFF5B6BE8)),
        (Platform.isAndroid ? 'DCIM' : 'Pictures', Icons.photo_camera_rounded, const Color(0xFFEB6834)),
        ('Documents', Icons.article_rounded, const Color(0xFF2A78D6)),
      ])
        if (Directory(joinPath(primaryRoot(), dir)).existsSync()) (joinPath(primaryRoot(), dir), icon, color),
    ];
    return NavigationDrawer(
      footer: SafeArea(
        top: false,
        child: ListTile(
          leading: const IconBadge(Icons.settings_rounded, Color(0xFF7A8699), size: 32),
          title: Text(l10n.settings),
          onTap: () => go(() => Navigator.of(outer).push(MaterialPageRoute(builder: (_) => const SettingsPage()))),
        ),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 16, 8),
          child: Row(
            children: [
              Image.asset('assets/icon/logo.png', width: 40, height: 40),
              const SizedBox(width: 12),
              Text(l10n.appTitle, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        _Section(
          'places',
          l10n.homeSectionPlaces,
          children: [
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
          ],
        ),
        if (app.bookmarks.isNotEmpty)
          _Section(
            'bookmarks',
            l10n.homeSectionBookmarks,
            children: [
              for (final b in app.bookmarks)
                ListTile(
                  leading: const IconBadge(Icons.star_rounded, Color(0xFFF2A900), size: 32),
                  title: Text(app.displayName(b), maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => go(() => openBookmark(outer, b)),
                ),
            ],
          ),
        _Section(
          'library',
          l10n.homeSectionLibrary,
          children: [
            for (final k in [FileKind.image, FileKind.video, FileKind.audio, FileKind.document, FileKind.archive])
              ListTile(
                leading: IconBadge(k.icon, k.accent, size: 32),
                title: Text(k.label),
                onTap: () => go(
                  () => Navigator.of(outer).push(MaterialPageRoute(builder: (_) => ItemsPage.kind(primaryRoot(), k))),
                ),
              ),
          ],
        ),
        _Section(
          'network',
          l10n.homeSectionNetwork,
          children: [
            ListTile(
              leading: const IconBadge(Icons.lan_rounded, Color(0xFF0277BD), size: 32),
              title: Text(l10n.homeServers),
              onTap: () => go(() => Nav.instance.value = Nav.network),
            ),
          ],
        ),
        _Section(
          'tools',
          l10n.homeSectionTools,
          children: [
            for (final t in homeTools())
              ListTile(
                leading: IconBadge(t.icon, t.color, size: 32),
                title: Text(t.label),
                onTap: () => go(() => t.open(outer)),
              ),
            ListTile(
              leading: IconBadge(Icons.widgets_rounded, scheme.outline, size: 32),
              title: Text(l10n.homeToolbox),
              onTap: () => go(() => Navigator.of(outer).push(MaterialPageRoute(builder: (_) => const AllToolsPage()))),
            ),
          ],
        ),
      ],
    );
  }
}

/// Seção recolhível do menu (como as abas do ES). Só "Locais" começa aberta; o que a pessoa
/// abrir ou fechar continua assim enquanto o app estiver aberto.
class _Section extends StatefulWidget {
  const _Section(this.id, this.title, {required this.children});
  final String id; // chave do estado aberto/fechado (o título muda com o idioma)
  final String title;
  final List<Widget> children;

  static final _open = <String>{'places'};

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Theme(
      // Sem as linhas divisórias que o ExpansionTile desenha ao abrir.
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: _Section._open.contains(widget.id),
        onExpansionChanged: (open) => open ? _Section._open.add(widget.id) : _Section._open.remove(widget.id),
        tilePadding: const EdgeInsets.fromLTRB(28, 0, 20, 0),
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: scheme.primary,
        collapsedIconColor: scheme.onSurfaceVariant,
        title: Text(
          widget.title,
          style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700, fontSize: 14),
        ),
        children: widget.children,
      ),
    );
  }
}
