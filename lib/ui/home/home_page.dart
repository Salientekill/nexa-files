import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/platform_bridge.dart';
import '../analysis/cleaner_page.dart';
import '../apps/apps_page.dart';
import '../analysis/items_page.dart';
import '../analysis/treemap_page.dart';
import '../network/wifi_share_page.dart';
import '../settings_page.dart';
import '../shell.dart';
import '../trash_page.dart';
import '../widgets/common.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static const _androidFolders = [
    ('Download', Icons.download_rounded, 'Downloads'),
    ('DCIM', Icons.photo_camera_rounded, 'Câmera'),
    ('Pictures', Icons.photo_library_rounded, 'Imagens'),
    ('Documents', Icons.article_rounded, 'Documentos'),
    ('Music', Icons.library_music_rounded, 'Músicas'),
    ('Movies', Icons.video_library_rounded, 'Filmes'),
  ];
  static const _windowsFolders = [
    ('Downloads', Icons.download_rounded, 'Downloads'),
    ('Desktop', Icons.desktop_windows_rounded, 'Área de trabalho'),
    ('Documents', Icons.article_rounded, 'Documentos'),
    ('Pictures', Icons.photo_library_rounded, 'Imagens'),
    ('Music', Icons.library_music_rounded, 'Músicas'),
    ('Videos', Icons.video_library_rounded, 'Vídeos'),
  ];

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final primary = app.volumes.isNotEmpty ? app.volumes.first.path : app.home;
        final folders = [
          for (final (dir, icon, label) in Platform.isWindows ? _windowsFolders : _androidFolders)
            if (Directory(joinPath(app.home, dir)).existsSync()) (joinPath(app.home, dir), icon, label),
        ];
        return Scaffold(
          body: RefreshIndicator(
            onRefresh: app.refreshVolumes,
            child: CustomScrollView(
              slivers: [
                SliverAppBar.large(
                  title: const Text('Nexa Files'),
                  actions: [
                    IconButton(
                      tooltip: 'Configurações',
                      icon: const Icon(Icons.settings_rounded),
                      onPressed: () => _push(context, const SettingsPage()),
                    ),
                  ],
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                  sliver: SliverList.list(
                    children: [
                      for (final v in app.volumes) ...[
                        _StorageCard(volume: v, onTap: () => Nav.instance.openFolder(v.path)),
                        const SizedBox(height: 12),
                      ],
                      const SectionHeader('Categorias'),
                      _CategoryGrid(onOpen: (k) => _push(context, ItemsPage.kind(primary, k))),
                      if (folders.isNotEmpty) ...[const SectionHeader('Acesso rápido'), _FolderChips(folders: folders)],
                      const SectionHeader('Ferramentas'),
                      GridView.count(
                        crossAxisCount: MediaQuery.sizeOf(context).width > 600 ? 6 : 4,
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        childAspectRatio: .95,
                        children: [
                          _ToolButton(
                            Icons.history_rounded,
                            'Recentes',
                            () => _push(context, ItemsPage.recent(primary)),
                          ),
                          if (Platform.isAndroid)
                            _ToolButton(Icons.apps_rounded, 'Apps', () => _push(context, const AppsPage())),
                          _ToolButton(
                            Icons.cleaning_services_rounded,
                            'Limpar',
                            () => _push(context, CleanerPage(root: primary)),
                          ),
                          _ToolButton(
                            Icons.dashboard_rounded,
                            'Mapa',
                            () => _push(context, TreemapPage(root: primary)),
                          ),
                          _ToolButton(Icons.wifi_rounded, 'Wi-Fi', () => _push(context, WifiSharePage(root: primary))),
                          _ToolButton(Icons.delete_outline_rounded, 'Lixeira', () => _push(context, const TrashPage())),
                        ],
                      ),
                      if (app.bookmarks.isNotEmpty) ...[
                        const SectionHeader('Favoritos'),
                        Card(
                          child: Column(
                            children: [
                              for (final b in app.bookmarks)
                                ListTile(
                                  leading: const FileIcon(path: '', isDir: true, size: 40),
                                  title: Text(baseName(b).isEmpty ? b : baseName(b)),
                                  subtitle: Text(b, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  trailing: IconButton(
                                    tooltip: 'Remover dos favoritos',
                                    icon: const Icon(Icons.star_rounded),
                                    onPressed: () => app.toggleBookmark(b),
                                  ),
                                  onTap: () => Nav.instance.openFolder(b),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StorageCard extends StatelessWidget {
  const _StorageCard({required this.volume, required this.onTap});
  final StorageVolume volume;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final f = volume.usedFraction;
    return Card(
      color: scheme.primaryContainer,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              SizedBox(
                width: 76,
                height: 76,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: f,
                      strokeWidth: 8,
                      strokeCap: StrokeCap.round,
                      color: UsageBar.statusColor(f),
                      backgroundColor: scheme.onPrimaryContainer.withValues(alpha: .12),
                    ),
                    Center(
                      child: Text(
                        formatPercent(f).replaceAll(',0', ''),
                        style: TextStyle(fontWeight: FontWeight.w800, color: scheme.onPrimaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          volume.removable ? Icons.sd_card_rounded : Icons.smartphone_rounded,
                          size: 18,
                          color: scheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            volume.label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onPrimaryContainer),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatBytes(volume.free),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800, color: scheme.onPrimaryContainer),
                    ),
                    Text(
                      'livres de ${formatBytes(volume.total)}',
                      style: TextStyle(color: scheme.onPrimaryContainer.withValues(alpha: .8)),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: scheme.onPrimaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.onOpen});
  final void Function(FileKind) onOpen;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final kinds = [FileKind.image, FileKind.video, FileKind.audio, FileKind.document, FileKind.apk, FileKind.archive];
    return GridView.count(
      crossAxisCount: MediaQuery.sizeOf(context).width > 600 ? 6 : 3,
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.05,
      children: [
        for (final k in kinds)
          Card(
            child: InkWell(
              onTap: () => onOpen(k),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: k.color(b).withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(k.icon, color: k.color(b), size: 28),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    k.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _FolderChips extends StatelessWidget {
  const _FolderChips({required this.folders});
  final List<(String, IconData, String)> folders;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (path, icon, label) in folders)
        ActionChip(avatar: Icon(icon, size: 18), label: Text(label), onPressed: () => Nav.instance.openFolder(path)),
    ],
  );
}

class _ToolButton extends StatelessWidget {
  const _ToolButton(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(18)),
              child: Icon(icon, color: scheme.onSecondaryContainer),
            ),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
