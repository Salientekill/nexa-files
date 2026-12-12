import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/overview.dart';
import '../../core/storage_index.dart';
import '../browser/entry_actions.dart';
import '../home/hub_tools.dart';
import '../widgets/common.dart';
import '../widgets/folder_icon.dart';
import 'items_page.dart';
import 'folder_sizes_page.dart';

// Cards da Análise no formato do ES: título com o total em destaque, uma linha de explicação, prévia
// dos maiores itens e "Ver tudo →" para a lista completa.

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

FsEntry _entry(AnalysisItem i) =>
    FsEntry(path: i.path, isDir: i.isDir, size: i.size, modified: i.modified ?? DateTime.now());

class PreviewCard extends StatelessWidget {
  const PreviewCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.onOpen,
    this.amount,
    this.why,
    this.rows = const [],
    this.action = 'Ver tudo',
  });

  final IconData icon;
  final Color color; // de toolColor()/FileKind.accent: identidade do card
  final String title;
  final String? amount;
  final String? why;
  final List<Widget> rows;
  final String action;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // O valor na cor do card, clareado no escuro para ler bem sobre o card tonal.
    final amountColor = dark ? Color.lerp(color, Colors.white, .3)! : color;
    return Card(
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconBadge(icon, color, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: title),
                          if (amount != null)
                            TextSpan(
                              text: '  $amount',
                              style: TextStyle(color: amountColor),
                            ),
                        ],
                      ),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              if (why != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(why!, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
                ),
              if (rows.isNotEmpty) const SizedBox(height: 6),
              ...rows,
              Center(
                child: TextButton.icon(
                  onPressed: onOpen,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: Text(action, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Linha da prévia: ícone (miniatura real em mídia e APK), nome, caminho ou detalhe, tamanho.
class PreviewRow extends StatelessWidget {
  const PreviewRow({
    super.key,
    required this.item,
    required this.subtitle,
    required this.onTap,
    this.onLongPress,
    this.leading,
    this.bar,
  });
  final AnalysisItem item;
  final (double, Color)? bar; // mini barra sob o texto: fração e cor
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      onLongPress: onLongPress,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              leading ?? FileIcon(path: item.path, isDir: item.isDir, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                    if (bar case (final f, final color))
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: f.clamp(0, 1),
                            minHeight: 3,
                            color: color,
                            backgroundColor: scheme.surfaceContainerHighest,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(formatBytes(item.size), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Prévia de um arquivo ou pasta: toque abre (pasta: lista de tamanhos), segurar abre o menu.
/// [onTap] substitui as duas coisas (ex.: itens da lixeira, que só se revisam na Lixeira).
PreviewRow itemPreview(
  BuildContext context,
  String root,
  AnalysisItem item,
  String subtitle, {
  VoidCallback? onTap,
  (double, Color)? bar,
}) => PreviewRow(
  item: item,
  subtitle: subtitle,
  bar: bar,
  onTap:
      onTap ??
      () =>
          item.isDir ? _push(context, FolderSizesPage(root: root, path: item.path)) : openEntry(context, _entry(item)),
  onLongPress: onTap != null ? null : () => showEntryMenu(context, _entry(item)),
);

String _where(String path) => AppState.instance.friendlyPath(parentOf(path));

/// "Todos os arquivos": os 3 maiores itens da raiz com tamanho, fatia do armazenamento e mini barra
/// (relativa à raiz analisada); "Ver tudo" abre a lista completa na raiz.
class AllFilesCard extends StatelessWidget {
  const AllFilesCard({super.key, required this.root, required this.index, required this.whole});
  final String root;
  final StorageIndex index;
  final int whole; // capacidade do volume (ou o tamanho da raiz)

  @override
  Widget build(BuildContext context) {
    final entries = folderSizes(index, root, whole: whole);
    if (entries.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final total = index.nodeAt(root)?.size ?? 0;
    return PreviewCard(
      icon: Icons.folder_copy_rounded,
      color: toolColor('map'),
      title: 'Todos os arquivos',
      amount: formatBytes(total),
      why: 'Pastas e arquivos pelo espaço que ocupam. Entre nas pastas para ver o que pesa.',
      rows: [
        for (final e in entries.take(3))
          itemPreview(
            context,
            root,
            e.item,
            [
              '${formatPercent(e.share)} do armazenamento',
              if (e.item.isDir) plural(e.files, 'arquivo', 'arquivos') else _where(e.item.path),
            ].join(' • '),
            bar: (
              total > 0 ? e.item.size / total : 0,
              e.item.isDir
                  ? theme.colorScheme.onSurfaceVariant.withValues(alpha: .55)
                  : FileKind.of(e.item.path).color(theme.brightness),
            ),
          ),
      ],
      onOpen: () => _push(context, FolderSizesPage(root: root)),
    );
  }
}

/// "Criados recentemente": novos ou alterados na última semana.
class RecentCard extends StatelessWidget {
  const RecentCard({super.key, required this.root, required this.recent});
  final String root;
  final RecentSummary recent;

  @override
  Widget build(BuildContext context) => PreviewCard(
    icon: Icons.history_rounded,
    color: toolColor('recent'),
    title: 'Criados recentemente',
    amount: formatBytes(recent.size),
    why:
        '${plural(recent.count, 'arquivo novo ou alterado', 'arquivos novos ou alterados')} '
        'nos últimos $recentCreatedDays dias.',
    rows: [
      for (final i in recent.newest)
        itemPreview(context, root, i, '${formatRelativeDate(i.modified!)} • ${_where(i.path)}'),
    ],
    onOpen: () => _push(context, ItemsPage.recent(root, days: recentCreatedDays)),
  );
}

/// "Pastas de apps": o que cada app guarda em Android/media|data|obb e em pastas próprias na raiz.
class AppFoldersCard extends StatelessWidget {
  const AppFoldersCard({super.key, required this.root, required this.apps});
  final String root;
  final List<AppFolder> apps;

  void _openApp(BuildContext context, AppFolder a) => a.folders.length == 1
      ? _push(context, FolderSizesPage(root: root, path: a.folders.first.path))
      : _push(context, ItemsPage.list(root, a.label, plural(a.folders.length, 'pasta', 'pastas'), a.folders));

  @override
  Widget build(BuildContext context) {
    final all = [for (final a in apps) ...a.folders]..sort((a, b) => b.size.compareTo(a.size));
    return PreviewCard(
      icon: Icons.folder_special_rounded,
      color: toolColor('apps'),
      title: 'Pastas de apps',
      amount: formatBytes(apps.fold(0, (s, a) => s + a.size)),
      why: 'Pastas criadas pelos seus apps. Confira e apague o que não usa mais.',
      rows: [
        for (final a in apps.take(3))
          PreviewRow(
            item: AnalysisItem(path: a.folders.first.path, size: a.size, isDir: true, label: a.label),
            leading: FolderIcon(path: a.folders.first.path, size: 40),
            subtitle: [
              plural(a.files, 'arquivo', 'arquivos'),
              if (a.folders.length > 1) plural(a.folders.length, 'pasta', 'pastas'),
            ].join(' • '),
            onTap: () => _openApp(context, a),
            onLongPress: a.folders.length == 1 ? () => showEntryMenu(context, _entry(a.folders.first)) : null,
          ),
      ],
      onOpen: () => _push(context, ItemsPage.list(root, 'Pastas de apps', plural(apps.length, 'app', 'apps'), all)),
    );
  }
}
