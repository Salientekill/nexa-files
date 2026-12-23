import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/platform_bridge.dart';
import '../../core/tags.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../browser/entry_actions.dart' show openBookmark;
import '../settings_page.dart';
import '../shell.dart';
import '../tags/tag_page.dart';
import '../tags/tag_widgets.dart';
import '../tags/tags_page.dart';
import '../update_prompt.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'hub_tools.dart';

/// Menu lateral (☰): armazenamento, favoritos, lixeira, cofre e ferramentas, com atualizações e configurações embaixo.
class HomeDrawer extends StatefulWidget {
  const HomeDrawer({super.key});

  @override
  State<HomeDrawer> createState() => _HomeDrawerState();
}

class _HomeDrawerState extends State<HomeDrawer> {
  String? _version;
  int? _trash;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = info.version);
      final items = await AppState.instance.trash.list();
      if (mounted) setState(() => _trash = items.fold<int>(0, (s, i) => s + i.size));
    } on Object catch (e) {
      debugPrint('Menu lateral: $e'); // sem versão ou tamanho, o menu funciona igual
    }
  }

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

    void push(Widget page) => go(() => Navigator.of(outer).push(MaterialPageRoute<void>(builder: (_) => page)));

    final here = BrowserController.instance.tabs.isEmpty
        ? app.volumes.firstOrNull
        : app.volumeOf(BrowserController.instance.tab.path);
    final folders = [
      for (final dir in ['Download', Platform.isAndroid ? 'DCIM/Camera' : 'Pictures'])
        if (Directory(joinPath(primaryRoot(), dir)).existsSync() && !app.isBookmarked(joinPath(primaryRoot(), dir)))
          (dir, joinPath(primaryRoot(), dir)),
    ];
    final tools = {for (final t in hubTools()) t.id: t};
    Widget header(String text, {double top = 4}) => Padding(
      padding: EdgeInsets.fromLTRB(12, top, 12, 4),
      child: Text(
        text,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
      ),
    );
    Widget icon(IconData i) => LineIcon(i, size: 22, color: scheme.onSurface.withValues(alpha: .87));
    return Drawer(
      width: 300,
      backgroundColor: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadiusDirectional.horizontal(end: Radius.circular(22))
            .resolve(Directionality.of(context)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: SafeArea(
        minimum: const EdgeInsets.symmetric(vertical: 18),
        // Com muitos favoritos ou letra grande o menu rola; senão, o fim fica colado embaixo.
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              sliver: SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset('assets/icon/logo.png', width: 40, height: 40),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.appTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                                if (_version case final v?)
                                  Text(
                                    l10n.homeVersion(v),
                                    style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    header(l10n.homeStorage),
                    for (final v in app.volumes)
                      _VolumeRow(v, active: v == here, onTap: () => go(() => Nav.instance.openPlace(v.path))),
                    header(l10n.homeSectionBookmarks, top: 10),
                    for (final (name, path) in folders)
                      _Row(
                        FileIcon(path: path, isDir: true, size: 28),
                        name,
                        onTap: () => go(() => Nav.instance.openPlace(path)),
                      ),
                    for (final b in app.bookmarks)
                      _Row(
                        PathIcon(path: b, size: 28, missingIsDir: true),
                        app.displayName(b),
                        onTap: () => go(() => openBookmark(outer, b)),
                      ),
                    Row(
                      children: [
                        Expanded(child: header(l10n.tags, top: 10)),
                        Padding(
                          padding: const EdgeInsets.only(top: 6), // alinhado ao título
                          child: TextButton(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            onPressed: () => push(const TagsPage()),
                            child: Text(
                              l10n.tagsEdit,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                    ListenableBuilder(
                      listenable: Tags.instance,
                      builder: (_, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final t in Tags.instance.all)
                            _Row(
                              TagDot(t.color, size: 14),
                              t.name,
                              count: Tags.instance.count(t.id),
                              onTap: () => push(TagPage(t.id)),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      child: Divider(height: 1, color: scheme.outlineVariant),
                    ),
                    for (final id in ['trash', 'vault'])
                      if (tools[id] case final t?)
                        _Row(
                          icon(t.icon),
                          t.label,
                          subtitle: id == 'trash' && (_trash ?? 0) > 0 ? formatBytes(_trash!) : null,
                          onTap: () => go(() => t.open(outer)),
                        ),
                    _Row(icon(Icons.widgets_rounded), l10n.homeAllTools, onTap: () => push(const AllToolsPage())),
                    const Spacer(),
                    const SizedBox(height: 8),
                    _Row(
                      icon(Icons.refresh_rounded),
                      l10n.settingsCheckUpdatesNow,
                      onTap: () => go(() => checkForUpdates(outer, manual: true)),
                    ),
                    _Row(icon(Icons.tune_rounded), l10n.settings, onTap: () => push(const SettingsPage())),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.label, {this.subtitle, this.count, required this.onTap});
  final int? count;
  final Widget icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            SizedBox(width: 28, child: Center(child: icon)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                  ),
                  if (subtitle case final s?)
                    Text(s, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            if (count case final n?)
              Text(
                '$n',
                semanticsLabel: context.l10n.nItems(n),
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Volume com a barra de uso; o que está aberto na aba Arquivos fica destacado.
class _VolumeRow extends StatelessWidget {
  const _VolumeRow(this.volume, {required this.active, required this.onTap});
  final StorageVolume volume;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = active ? scheme.onSecondaryContainer : scheme.onSurface;
    final f = volume.usedFraction;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: active ? scheme.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: Center(child: LineIcon(volumeIcon(volume), size: 22, color: fg)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: BrowserController.shortVolume(volume.label),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                            color: fg,
                          ),
                          children: [
                            TextSpan(
                              text: ' · ${context.l10n.homeFree(formatBytes(volume.free))}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w400,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: f,
                          minHeight: 4,
                          color: usageColor(f, scheme),
                          backgroundColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
