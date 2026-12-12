import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/platform_bridge.dart';
import '../browser/browser_controller.dart';
import '../trash_page.dart';
import '../widgets/common.dart';
import 'cleaner_page.dart';
import 'items_page.dart';
import 'treemap_page.dart';

class AnalysisPage extends StatefulWidget {
  const AnalysisPage({super.key});

  @override
  State<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends State<AnalysisPage> {
  String? _root;

  String _currentRoot(AppState app) => _root ?? (app.volumes.isNotEmpty ? app.volumes.first.path : app.home);

  /// Analisa a pasta aberta na aba Arquivos (evita um seletor de pastas extra).
  void _pickFolder() => setState(() => _root = BrowserController.instance.tab.path);

  void _push(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final root = _currentRoot(app);
        final vol = app.volumes.where((v) => v.path == root).firstOrNull;
        return Scaffold(
          appBar: AppBar(title: const Text('Análise')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
            children: [
              _RootSelector(
                volumes: app.volumes,
                root: root,
                volume: vol,
                onSelect: (p) => setState(() => _root = p),
                onPickFolder: _pickFolder,
              ),
              const SectionHeader('Ferramentas'),
              _ToolGrid(
                tools: [
                  _Tool(
                    Icons.dashboard_rounded,
                    'Mapa de espaço',
                    'O que ocupa mais',
                    () => _push(TreemapPage(root: root)),
                  ),
                  _Tool(
                    Icons.cleaning_services_rounded,
                    'Limpeza',
                    'Lixo e temporários',
                    () => _push(CleanerPage(root: root)),
                  ),
                  _Tool(
                    Icons.file_copy_rounded,
                    'Duplicados',
                    'Cópias idênticas',
                    () => _push(ItemsPage.duplicates(root)),
                  ),
                  _Tool(
                    Icons.sd_card_alert_rounded,
                    'Arquivos grandes',
                    'Acima de 100 MB',
                    () => _push(ItemsPage.large(root)),
                  ),
                  _Tool(Icons.delete_sweep_rounded, 'Lixeira', 'Restaurar ou esvaziar', () => _push(const TrashPage())),
                ],
              ),
              const SectionHeader('Por tipo de arquivo'),
              Card(
                child: Column(
                  children: [
                    for (final k in FileKind.values.where((k) => k != FileKind.other))
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: k.color(Theme.of(context).brightness).withValues(alpha: .16),
                          child: Icon(k.icon, color: k.color(Theme.of(context).brightness)),
                        ),
                        title: Text(k.label),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _push(ItemsPage.kind(root, k)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RootSelector extends StatelessWidget {
  const _RootSelector({
    required this.volumes,
    required this.root,
    required this.volume,
    required this.onSelect,
    required this.onPickFolder,
  });

  final List<StorageVolume> volumes;
  final String root;
  final StorageVolume? volume;
  final void Function(String) onSelect;
  final VoidCallback onPickFolder;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Analisando', style: TextStyle(color: scheme.onPrimaryContainer.withValues(alpha: .8))),
            const SizedBox(height: 4),
            Text(
              volume?.label ?? root,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w800),
            ),
            if (volume != null && volume!.total > 0) ...[
              const SizedBox(height: 14),
              UsageBar(volume!.usedFraction),
              const SizedBox(height: 8),
              Text(
                '${formatBytes(volume!.used)} usados de ${formatBytes(volume!.total)} • '
                '${formatBytes(volume!.free)} livres',
                style: TextStyle(color: scheme.onPrimaryContainer),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in volumes)
                  ChoiceChip(label: Text(v.label), selected: v.path == root, onSelected: (_) => onSelect(v.path)),
                ActionChip(
                  avatar: const Icon(Icons.folder_open_rounded, size: 18),
                  label: const Text('Pasta aberta em Arquivos'),
                  onPressed: onPickFolder,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Tool {
  const _Tool(this.icon, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class _ToolGrid extends StatelessWidget {
  const _ToolGrid({required this.tools});
  final List<_Tool> tools;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GridView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisExtent: 112,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: tools.length,
      itemBuilder: (_, i) {
        final t = tools[i];
        return Card(
          child: InkWell(
            onTap: t.onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(t.icon, color: scheme.primary, size: 28),
                  const Spacer(),
                  Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(t.subtitle, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
