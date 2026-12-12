import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/platform_bridge.dart';
import '../../core/storage_index_service.dart';
import '../browser/browser_controller.dart';
import '../home/hub_tools.dart';
import '../trash_page.dart';
import '../widgets/common.dart';
import 'cleaner_page.dart';
import 'index_status.dart';
import 'items_page.dart';
import 'treemap_page.dart';

class AnalysisPage extends StatefulWidget {
  const AnalysisPage({super.key});

  @override
  State<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends State<AnalysisPage> {
  String? _root;
  String? _requested; // raiz cujo índice já foi pedido

  String _currentRoot(AppState app) => _root ?? (app.volumes.isNotEmpty ? app.volumes.first.path : app.home);

  /// Analisa a pasta aberta na aba Arquivos (evita um seletor de pastas extra).
  void _pickFolder() => setState(() => _root = BrowserController.instance.tab.path);

  void _push(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final index = StorageIndexService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([app, index]),
      builder: (context, _) {
        final root = _currentRoot(app);
        final vol = app.volumes.where((v) => v.path == root).firstOrNull;
        if (_requested != root) {
          _requested = root;
          // Só o índice salvo: a varredura começa ao abrir uma ferramenta (no Windows a raiz pode ser C:\).
          index.preload(root).then((_) {}, onError: (Object e) => debugPrint('Falha ao carregar a análise: $e'));
        }
        final idx = index.indexFor(root);
        final kindSizes = idx?.sizeByKind(root) ?? const {};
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
                status: idx != null
                    ? analyzedAgo(idx.scannedAt)
                    : index.isBusy(root)
                    ? 'Analisando… ${plural(index.scanned, 'arquivo', 'arquivos')}'
                    : null,
              ),
              const SectionHeader('Ferramentas'),
              _ToolGrid(
                tools: [
                  _Tool(
                    Icons.dashboard_rounded,
                    toolColor('map'),
                    'Mapa de espaço',
                    'O que ocupa mais',
                    () => _push(TreemapPage(root: root)),
                  ),
                  _Tool(
                    Icons.cleaning_services_rounded,
                    toolColor('clean'),
                    'Limpeza',
                    'Lixo e temporários',
                    () => _push(CleanerPage(root: root)),
                  ),
                  _Tool(
                    Icons.file_copy_rounded,
                    toolColor('dupes'),
                    'Duplicados',
                    'Cópias idênticas',
                    () => _push(ItemsPage.duplicates(root)),
                  ),
                  _Tool(
                    Icons.sd_card_alert_rounded,
                    toolColor('large'),
                    'Arquivos grandes',
                    'Acima de 100 MB',
                    () => _push(ItemsPage.large(root)),
                  ),
                  _Tool(
                    Icons.delete_sweep_rounded,
                    toolColor('trash'),
                    'Lixeira',
                    'Restaurar ou esvaziar',
                    () => _push(const TrashPage()),
                  ),
                ],
              ),
              const SectionHeader('Por tipo de arquivo'),
              Card(
                child: Column(
                  children: [
                    for (final k in FileKind.values.where((k) => k != FileKind.other))
                      ListTile(
                        leading: IconBadge(k.icon, k.accent, size: 36),
                        title: Text(k.label),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (kindSizes[k] != null)
                              Text(
                                formatBytes(kindSizes[k]!),
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                              ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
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
    this.status,
  });

  final List<StorageVolume> volumes;
  final String root;
  final StorageVolume? volume;
  final void Function(String) onSelect;
  final VoidCallback onPickFolder;
  final String? status; // "analisado há 5 min" ou progresso da varredura

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final v = volume;
    final folder = v == null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (v != null && v.total > 0)
                  UsageRing(v.usedFraction, size: 64, stroke: 6)
                else
                  IconBadge(Icons.folder_open_rounded, toolColor('report'), size: 56),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        v?.label ?? AppState.instance.friendlyPath(root),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if (v != null && v.total > 0)
                        Text(
                          '${formatBytes(v.used)} usados • ${formatBytes(v.free)} livres',
                          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                        ),
                      if (status != null) Text(status!, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final vol in volumes) ...[
                    ChoiceChip(
                      avatar: Icon(vol.removable ? Icons.sd_card_rounded : Icons.smartphone_rounded, size: 18),
                      label: Text(vol.label),
                      selected: vol.path == root,
                      showCheckmark: false,
                      onSelected: (_) => onSelect(vol.path),
                    ),
                    const SizedBox(width: 8),
                  ],
                  ChoiceChip(
                    avatar: const Icon(Icons.folder_open_rounded, size: 18),
                    label: const Text('Pasta atual'),
                    tooltip: 'Analisar a pasta aberta na aba Arquivos',
                    selected: folder,
                    showCheckmark: false,
                    onSelected: (_) => onPickFolder(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tool {
  const _Tool(this.icon, this.color, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final Color color;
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
    return Card(
      child: Column(
        children: [
          for (final t in tools)
            ListTile(
              leading: IconBadge(t.icon, t.color),
              title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(t.subtitle, style: TextStyle(color: scheme.onSurfaceVariant)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: t.onTap,
            ),
        ],
      ),
    );
  }
}
