import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/analysis.dart';
import '../../core/apps.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../../core/jobs.dart';
import '../../core/platform_bridge.dart';
import '../../core/storage_index_service.dart';
import '../widgets/common.dart';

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
  final Set<String> _checked = {};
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
    final temps = <String>[
      (await getTemporaryDirectory()).path, // cache do próprio app
      if (Platform.isWindows) ...[if (Platform.environment['TEMP'] != null) Platform.environment['TEMP']!],
    ];
    // Pacotes instalados: pastas em Android/media de apps que não existem mais viram lixo.
    final installed = Platform.isAndroid
        ? await listApps().then((a) => {for (final x in a) x.package}).catchError((_) => <String>{})
        : <String>{};
    // Com o índice carregado, só as pastas de cache fora dele são percorridas.
    final index = StorageIndexService.instance.indexFor(widget.root);
    final job = junkJob(widget.root, temps, installed, (n) {
      if (mounted) setState(() => _scanned = n);
    }, index: index);
    _job = job;
    try {
      final groups = await job.result;
      if (!mounted) return;
      setState(() {
        _groups = groups;
        for (final g in groups.where((g) => g.preselect)) {
          _checked.addAll(g.items.map((i) => i.path));
        }
      });
    } on JobCancelled {
      // Saiu da tela.
    } catch (e) {
      if (mounted) showSnack(context, 'Falha na análise: $e');
    }
  }

  int get _checkedSize =>
      _groups?.expand((g) => g.items).where((i) => _checked.contains(i.path)).fold<int>(0, (s, i) => s + i.size) ?? 0;

  Future<void> _clean() async {
    final ok = await confirm(
      context,
      'Limpar ${formatBytes(_checkedSize)}?',
      '${plural(_checked.length, 'arquivo', 'arquivos')} serão apagados permanentemente.',
      ok: 'Limpar',
      destructive: true,
    );
    if (!ok) return;
    setState(() => _cleaning = true);
    var freed = 0, failed = 0;
    final sizes = {for (final i in _groups!.expand((g) => g.items)) i.path: i.size};
    for (final p in _checked) {
      try {
        await deletePermanently(p); // também pastas (restos de apps desinstalados)
        freed += sizes[p] ?? 0;
      } on FileSystemException {
        failed++; // em uso ou sem permissão
      }
    }
    await scanMedia(_checked);
    StorageIndexService.instance.markDirty(_checked);
    if (!mounted) return;
    showSnack(context, '${formatBytes(freed)} liberados${failed > 0 ? ' • $failed em uso foram ignorados' : ''}');
    setState(() {
      _groups = null;
      _checked.clear();
      _cleaning = false;
      _scanned = 0;
    });
    _scan();
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Limpeza')),
      bottomNavigationBar: groups == null || groups.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: _checked.isEmpty || _cleaning ? null : _clean,
                  icon: _cleaning
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.cleaning_services_rounded),
                  label: Padding(padding: const EdgeInsets.all(14), child: Text('Limpar ${formatBytes(_checkedSize)}')),
                ),
              ),
            ),
      body: groups == null
          ? EmptyState(
              icon: Icons.cleaning_services_rounded,
              title: 'Procurando lixo…',
              message: '${plural(_scanned, 'arquivo', 'arquivos')} verificados',
              action: const SizedBox(width: 200, child: LinearProgressIndicator()),
            )
          : groups.isEmpty
          ? const EmptyState(icon: Icons.verified_rounded, title: 'Tudo limpo!', message: 'Nenhum lixo encontrado.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                for (final g in groups) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: ExpansionTile(
                      shape: const Border(),
                      leading: Checkbox(
                        value: g.items.every((i) => _checked.contains(i.path))
                            ? true
                            : g.items.any((i) => _checked.contains(i.path))
                            ? null
                            : false,
                        tristate: true,
                        onChanged: (v) => setState(
                          () => v == true
                              ? _checked.addAll(g.items.map((i) => i.path))
                              : _checked.removeAll(g.items.map((i) => i.path)),
                        ),
                      ),
                      title: Text(g.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        '${formatBytes(g.size)} • ${plural(g.items.length, 'arquivo', 'arquivos')}\n${g.description}',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                      children: [
                        for (final i in g.items.take(200))
                          CheckboxListTile(
                            value: _checked.contains(i.path),
                            onChanged: (v) => setState(() => v! ? _checked.add(i.path) : _checked.remove(i.path)),
                            title: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                              '${formatBytes(i.size)} • ${parentOf(i.path)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        if (g.items.length > 200)
                          ListTile(title: Text('+ ${plural(g.items.length - 200, 'arquivo', 'arquivos')}')),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
