import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../../core/storage_report.dart';
import '../browser/browser_controller.dart';
import '../shell.dart';
import '../trash_page.dart';
import '../home/hub_tools.dart';
import '../widgets/common.dart';
import '../widgets/folder_icon.dart';
import 'cleaner_page.dart';
import 'index_status.dart';
import 'items_page.dart';
import 'treemap_page.dart';

/// Análise completa de um volume (aberta pelo "%" ao lado do caminho): rosca por tipo e cartões
/// de recentes, lixo, duplicados, grandes, redundantes, pastas de apps e lixeira.
class StorageReportPage extends StatefulWidget {
  const StorageReportPage({super.key, required this.root});
  final String root;

  @override
  State<StorageReportPage> createState() => _StorageReportPageState();
}

class _StorageReportPageState extends State<StorageReportPage> {
  final _index = StorageIndexService.instance;
  StorageIndex? _source; // índice de onde saiu o relatório atual
  StorageIndex? _computing; // índice cujo relatório está sendo calculado
  StorageReport? _report;
  String? _error;
  List<(AnalysisItem, String)>? _appFolders;
  int? _trashSize;

  @override
  void initState() {
    super.initState();
    _index.addListener(_sync);
    _index
        .ensureLoaded(widget.root)
        .then(
          (_) => _sync(),
          onError: (Object e) {
            if (mounted) setState(() => _error = '$e');
          },
        );
    AppState.instance.trash.list().then((items) {
      if (mounted) setState(() => _trashSize = items.fold<int>(0, (s, i) => s + i.size));
    });
  }

  @override
  void dispose() {
    _index.removeListener(_sync);
    super.dispose();
  }

  /// Recalcula o relatório quando o índice muda (carregou, atualizou); senão só redesenha o progresso.
  void _sync() {
    if (!mounted) return;
    final idx = _index.indexFor(widget.root);
    if (idx == null || identical(idx, _source) || identical(idx, _computing)) return setState(() {});
    _computing = idx;
    // Percorre o índice inteiro: num isolate, para não travar a interface.
    _reportOf(idx, widget.root).then(
      (r) {
        if (!mounted || !identical(idx, _computing)) return;
        setState(() {
          _source = idx;
          _report = r;
        });
        _findAppFolders(r);
      },
      onError: (Object e) {
        if (mounted) setState(() => _error = '$e');
      },
    );
  }

  static Future<StorageReport> _reportOf(StorageIndex idx, String root) =>
      queryIndex(idx, (i) => reportFromIndex(i, root));

  Future<void> _findAppFolders(StorageReport r) async {
    final apps = <(AnalysisItem, String)>[];
    for (final f in r.topFolders) {
      final pkg = await folderApp(f.path);
      if (pkg != null) apps.add((f, pkg));
    }
    if (mounted && identical(r, _report)) setState(() => _appFolders = apps);
  }

  void _push(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final vol = app.volumeOf(widget.root);
    final r = _report;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Análise do armazenamento'),
            Text(
              [app.displayName(widget.root), if (_source != null) analyzedAgo(_source!.scannedAt)].join(' • '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [IndexRefreshButton(path: widget.root)],
        bottom: r != null && _index.isBusy(widget.root)
            ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2))
            : null,
      ),
      body: _error != null
          ? EmptyState(icon: Icons.error_outline_rounded, title: 'Falha na análise', message: _error)
          : r == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text('${formatCount(_index.scanned)} arquivos analisados…'),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _Donut(report: r, total: vol?.total, free: vol?.free),
                const SizedBox(height: 12),
                _card(
                  Icons.folder_copy_rounded,
                  'Todos os arquivos',
                  '${formatCount(r.files)} arquivos • ${formatBytes(r.size)}',
                  () => _push(TreemapPage(root: widget.root)),
                ),
                _card(
                  Icons.schedule_rounded,
                  'Arquivos criados recentemente',
                  '${formatCount(r.recentCount)} nos últimos $recentDays dias • ${formatBytes(r.recentSize)}',
                  () => _push(ItemsPage.recent(widget.root, days: recentDays)),
                ),
                _card(
                  Icons.cleaning_services_rounded,
                  'Arquivos de lixo',
                  'Miniaturas em cache e temporários • ${formatBytes(r.thumbsSize + r.redundantSize)}',
                  () => _push(CleanerPage(root: widget.root)),
                  action: 'Limpar agora',
                ),
                _card(
                  Icons.content_copy_rounded,
                  'Arquivos duplicados',
                  'Compara o conteúdo dos arquivos (pode demorar)',
                  () => _push(ItemsPage.duplicates(widget.root)),
                ),
                _card(
                  Icons.insert_drive_file_rounded,
                  'Arquivos grandes',
                  '${formatCount(r.largeCount)} com ${formatBytes(largeMinBytes)} ou mais • ${formatBytes(r.largeSize)}',
                  () => _push(ItemsPage.large(widget.root, minBytes: largeMinBytes)),
                ),
                _card(
                  Icons.layers_clear_rounded,
                  'Arquivos redundantes',
                  '${formatCount(r.redundant.length)} itens (.tmp, .log, vazios e pastas vazias) • '
                      '${formatBytes(r.redundantSize)}',
                  r.redundant.isEmpty
                      ? null
                      : () => _push(
                          ItemsPage.list(
                            widget.root,
                            'Arquivos redundantes',
                            'Temporários, logs, arquivos e pastas vazios',
                            r.redundant,
                          ),
                        ),
                ),
                _card(
                  Icons.apps_rounded,
                  'Pastas associadas a aplicativos',
                  _appFolders == null
                      ? 'Identificando…'
                      : '${formatCount(_appFolders!.length)} pastas • '
                            '${formatBytes(_appFolders!.fold<int>(0, (s, a) => s + a.$1.size))}',
                  _appFolders == null || _appFolders!.isEmpty ? null : () => _push(_AppFoldersPage(_appFolders!)),
                ),
                _card(
                  Icons.delete_outline_rounded,
                  'Lixeira',
                  _trashSize == null ? '…' : formatBytes(_trashSize!),
                  () => _push(const TrashPage()),
                ),
              ],
            ),
    );
  }

  /// Mesmas cores dos recursos na tela inicial (limpeza, duplicados, lixeira…).
  static final _cardColors = <IconData, Color>{
    Icons.folder_copy_rounded: const Color(0xFF00897B),
    Icons.schedule_rounded: toolColor('recent'),
    Icons.cleaning_services_rounded: toolColor('clean'),
    Icons.content_copy_rounded: toolColor('dupes'),
    Icons.insert_drive_file_rounded: toolColor('large'),
    Icons.layers_clear_rounded: const Color(0xFF7A8699),
    Icons.apps_rounded: toolColor('apps'),
    Icons.delete_outline_rounded: toolColor('trash'),
  };

  Widget _card(IconData icon, String title, String subtitle, VoidCallback? onTap, {String? action}) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: IconBadge(icon, _cardColors[icon] ?? scheme.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: action != null
            ? FilledButton.tonal(onPressed: onTap, child: Text(action))
            : (onTap == null ? null : const Icon(Icons.chevron_right_rounded)),
        onTap: onTap,
      ),
    );
  }
}

class _Donut extends StatelessWidget {
  const _Donut({required this.report, this.total, this.free});
  final StorageReport report;
  final int? total, free;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final kinds = [...report.sizeByKind.entries.where((e) => e.value > 0)]..sort((a, b) => b.value.compareTo(a.value));
    final used = total != null && free != null ? total! - free! : report.size;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              width: 140,
              height: 140,
              child: CustomPaint(
                painter: _DonutPainter([
                  for (final e in kinds) (e.value.toDouble(), e.key.color(b)),
                ], scheme.surfaceContainerHighest),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        total == null ? formatBytes(report.size) : formatPercent(used / total!),
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                      ),
                      if (total != null)
                        Text(
                          '${formatBytes(used)} / ${formatBytes(total!)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final e in kinds.take(7))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(color: e.key.color(b), borderRadius: BorderRadius.circular(3)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(e.key.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          Text(formatBytes(e.value), style: TextStyle(color: scheme.onSurfaceVariant)),
                        ],
                      ),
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

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.parts, this.track);
  final List<(double, Color)> parts;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0, gap = .03; // pequena folga entre fatias
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, 2 * pi, false, paint..color = track);
    final sum = parts.fold<double>(0, (s, p) => s + p.$1);
    if (sum <= 0) return;
    var start = -pi / 2;
    for (final (v, c) in parts) {
      final sweep = 2 * pi * v / sum;
      if (sweep > gap * 2) canvas.drawArc(rect, start + gap / 2, sweep - gap, false, paint..color = c);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.parts != parts;
}

class _AppFoldersPage extends StatelessWidget {
  const _AppFoldersPage(this.folders);
  final List<(AnalysisItem, String)> folders;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pastas de aplicativos')),
    body: ListView(
      children: [
        for (final (f, _) in folders)
          ListTile(
            leading: FolderIcon(path: f.path),
            title: Text(f.name),
            subtitle: Text(formatBytes(f.size)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              Nav.instance.value = Nav.files;
              BrowserController.instance.open(f.path);
            },
          ),
      ],
    ),
  );
}
