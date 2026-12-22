import 'package:material_ui/material_ui.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/jobs.dart';
import '../../core/storage_index_service.dart';
import '../home/hub_tools.dart';
import 'common.dart';
import '../../l10n/l10n.dart';
import 'line_icon.dart';

/// Escolhe arquivos de um tipo (vídeos, músicas…) de todo o armazenamento, mais recentes primeiro.
/// Devolve os caminhos na ordem em que foram tocados, ou null se cancelou.
/// [exts] restringe ainda mais (ex.: só "pdf" dentro de Documentos).
Future<List<String>?> pickFiles(
  BuildContext context,
  FileKind kind, {
  bool multiple = false,
  String? title,
  Set<String>? exts,
}) => Navigator.of(context).push<List<String>>(
  MaterialPageRoute(
    builder: (_) => _PickerPage(kind: kind, multiple: multiple, title: title, exts: exts),
  ),
);

class _PickerPage extends StatefulWidget {
  const _PickerPage({required this.kind, required this.multiple, this.title, this.exts});
  final FileKind kind;
  final bool multiple;
  final String? title;
  final Set<String>? exts;

  @override
  State<_PickerPage> createState() => _PickerPageState();
}

class _PickerPageState extends State<_PickerPage> {
  late final Job<List<AnalysisItem>> _job = _kindJob(primaryRoot(), widget.kind, widget.exts);

  /// Só os mais novos chegam à interface (o filtro por nome vale sobre eles).
  static const _max = 5000;

  // Fora do State: a consulta roda no isolate do índice e não pode levar o widget junto.
  static Job<List<AnalysisItem>> _kindJob(String root, FileKind kind, Set<String>? exts) => indexJob(
    root,
    (i) =>
        i.filesOfKind(root, kind).where((f) => exts == null || exts.contains(extensionOf(f.path))).take(_max).toList(),
    (_) {},
  );
  List<AnalysisItem>? _items;
  final _chosen = <String>[];
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _job.result.then((items) {
      if (mounted) setState(() => _items = items); // já vêm mais novos primeiro
    }, onError: (_) => mounted ? setState(() => _items = const []) : null);
  }

  @override
  void dispose() {
    _job.cancel();
    super.dispose();
  }

  void _tap(String path) {
    if (!widget.multiple) return Navigator.pop(context, [path]);
    setState(() => _chosen.contains(path) ? _chosen.remove(path) : _chosen.add(path));
  }

  @override
  Widget build(BuildContext context) {
    final items = _items?.where((i) => baseName(i.path).toLowerCase().contains(_filter)).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? context.l10n.commonPickKind(widget.kind.label.toLowerCase())),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const LineIcon(Icons.search_rounded),
                hintText: context.l10n.commonFilterByName,
              ),
              onChanged: (t) => setState(() => _filter = t.trim().toLowerCase()),
            ),
          ),
        ),
      ),
      floatingActionButton: widget.multiple && _chosen.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.pop(context, List<String>.of(_chosen)),
              icon: const LineIcon(Icons.check_rounded),
              label: Text(context.l10n.commonUseCount(_chosen.length)),
            )
          : null,
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? EmptyState(icon: widget.kind.icon, title: context.l10n.commonNothingFound)
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final it = items[i];
                final order = _chosen.indexOf(it.path);
                return ListTile(
                  leading: FileIcon(path: it.path, isDir: false, size: 44),
                  title: Text(baseName(it.path), maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '${formatBytes(it.size)} • ${AppState.instance.friendlyPath(parentOf(it.path))}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: order < 0 ? null : CircleAvatar(radius: 14, child: Text('${order + 1}')),
                  selected: order >= 0,
                  onTap: () => _tap(it.path),
                );
              },
            ),
    );
  }
}
