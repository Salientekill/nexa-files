import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/insights.dart';
import '../../core/insights_service.dart';
import '../../core/job_builders.dart';
import '../../core/jobs.dart';
import '../../core/platform_bridge.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/run_each.dart';
import '../widgets/line_icon.dart';

/// Encontra lixo comum e apaga só o que a pessoa marcar.
class CleanerPage extends StatefulWidget {
  const CleanerPage({super.key, required this.root});
  final String root;

  @override
  State<CleanerPage> createState() => _CleanerPageState();
}

class _CleanerPageState extends State<CleanerPage> {
  Job<List<JunkGroup>>? _job;
  List<JunkGroup>? _groups;
  String? _error;
  final Set<String> _checked = {};
  final Set<JunkKind> _open = {};
  int _scanned = 0;
  bool _cleaning = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _job?.cancel();
    super.dispose();
  }

  Future<void> _scan() async {
    void progress(int n) {
      if (mounted) setState(() => _scanned = n);
    }

    try {
      // Com o índice carregado, só as pastas de cache fora dele são percorridas (e a Análise já pode
      // ter calculado tudo para esta versão do índice).
      final index = StorageIndexService.instance;
      final (temps, apps) = await junkInputs();
      if (!mounted) return;
      final job = _job = index.indexFor(widget.root) != null
          ? index.queryJob(widget.root, junkQuery(widget.root, temps, apps.keys.toSet()), onProgress: progress)
          : junkJob(widget.root, temps, apps.keys.toSet(), progress);
      final groups = await job.result;
      if (!mounted) return;
      setState(() {
        _groups = groups;
        for (final g in groups.where((g) => g.kind.disposable)) {
          _checked.addAll(g.items.map((i) => i.path));
        }
      });
    } on JobCancelled {
      // Saiu da tela.
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _retry() {
    setState(() {
      _error = null;
      _scanned = 0;
    });
    _scan();
  }

  int get _checkedSize =>
      _groups?.expand((g) => g.items).where((i) => _checked.contains(i.path)).fold<int>(0, (s, i) => s + i.size) ?? 0;

  Future<void> _clean() async {
    final l = context.l10n;
    final picked = [
      for (final g in _groups!)
        for (final i in g.items)
          if (_checked.contains(i.path)) (g.kind, i),
    ];
    final forever = picked.where((p) => p.$1.disposable).length, toTrash = picked.length - forever;
    final ok = await confirm(
      context,
      l.analysisCleanConfirmTitle(formatBytes(_checkedSize)),
      [
        if (forever > 0) l.analysisCleanConfirmMessage(forever),
        if (toTrash > 0) l.analysisCleanTrashNote(toTrash),
      ].join('\n\n'),
      ok: l.clear,
      cancel: l.cancel,
      destructive: forever > 0,
    );
    if (!ok || !mounted) return;
    setState(() => _cleaning = true);
    var freed = 0, trashed = 0;
    final trash = AppState.instance.trash;
    final title = toTrash == 0
        ? l.deleteRunning
        : forever == 0
        ? l.trashMoving
        : l.cleanRunning;
    final r = await runEach(context, title, picked, (p, _) async {
      final (kind, i) = p;
      if (kind.disposable) {
        await deletePermanently(i.path);
        freed += i.size;
      } else {
        await trash.moveToTrash(i.path); // também pastas (restos de apps desinstalados)
        trashed += i.size;
      }
      return true;
    });
    final gone = {for (final (_, i) in r.done) i.path};
    await scanMedia(gone);
    StorageIndexService.instance.markDirty(gone);
    InsightsService.instance.recheck(widget.root).ignore(); // o card mostra o que sobrou
    if (!mounted) return;
    showSnack(
      context,
      [
        if (freed > 0 || trashed == 0) l.analysisFreed(formatBytes(freed)),
        if (trashed > 0) l.analysisCleanTrashed(formatBytes(trashed)),
        if (r.failed > 0) l.analysisInUseSkipped(r.failed),
      ].join(' · '),
    );
    setState(() {
      _groups = [
        for (final g in _groups!)
          if (g.items.where((i) => !gone.contains(i.path)).toList() case final left when left.isNotEmpty)
            JunkGroup(g.kind, left),
      ];
      _checked.removeAll(gone);
      _cleaning = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.analysisToolCleaner)),
      bottomNavigationBar: groups == null || groups.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: _checked.isEmpty || _cleaning ? null : _clean,
                  icon: _cleaning
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const LineIcon(Icons.cleaning_services_rounded),
                  label: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(context.l10n.analysisCleanButton(formatBytes(_checkedSize))),
                  ),
                ),
              ),
            ),
      body: _error != null
          ? EmptyState(
              icon: Icons.error_outline_rounded,
              title: context.l10n.analysisFailedTitle,
              message: _error,
              action: FilledButton.tonal(onPressed: _retry, child: Text(context.l10n.retry)),
            )
          : groups == null
          ? EmptyState(
              icon: Icons.cleaning_services_rounded,
              title: context.l10n.analysisSearchingJunk,
              message: context.l10n.analysisNFilesChecked(_scanned),
              action: const SizedBox(width: 200, child: LinearProgressIndicator()),
            )
          : groups.isEmpty
          ? EmptyState(
              icon: Icons.verified_rounded,
              title: context.l10n.analysisAllClean,
              message: context.l10n.analysisNoJunk,
            )
          : CustomScrollView(
              slivers: [
                for (final g in groups) ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    sliver: SliverToBoxAdapter(child: _header(g)),
                  ),
                  // Todos os itens, montados só quando aparecem: nada marcado fica fora da vista.
                  if (_open.contains(g.kind))
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverList.builder(itemCount: g.items.length, itemBuilder: (_, k) => _item(g.items[k])),
                    ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
    );
  }

  Widget _header(JunkGroup g) {
    final scheme = Theme.of(context).colorScheme;
    final picked = g.items.where((i) => _checked.contains(i.path)).length;
    final all = picked == g.items.length, open = _open.contains(g.kind);
    final paths = g.items.map((i) => i.path);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: Checkbox(
              semanticLabel: g.title,
              value: all ? true : (picked == 0 ? false : null),
              tristate: true,
              onChanged: _cleaning
                  ? null
                  : (_) => setState(() => all ? _checked.removeAll(paths) : _checked.addAll(paths)),
            ),
            title: Text(g.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(
              '${formatBytes(g.size)} · ${context.l10n.nItems(g.items.length)}\n${g.description}',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            trailing: LineIcon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded),
            onTap: () => setState(() => open ? _open.remove(g.kind) : _open.add(g.kind)),
          ),
          if (g.kind == JunkKind.leftovers)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: WarningText(context.l10n.analysisLeftoversWarning),
            ),
        ],
      ),
    );
  }

  Widget _item(AnalysisItem i) => CheckboxListTile(
    value: _checked.contains(i.path),
    onChanged: _cleaning ? null : (v) => setState(() => v! ? _checked.add(i.path) : _checked.remove(i.path)),
    title: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text('${formatBytes(i.size)} · ${parentOf(i.path)}', maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}
