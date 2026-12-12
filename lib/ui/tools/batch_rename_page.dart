import 'package:material_ui/material_ui.dart';

import '../../core/batch_rename.dart';
import '../../core/fs.dart';
import '../browser/browser_controller.dart';
import '../widgets/common.dart';

/// Renomear vários itens de uma vez (numerar ou localizar/substituir), com prévia de cada nome.
class BatchRenamePage extends StatefulWidget {
  const BatchRenamePage({super.key, required this.dir, required this.names});
  final String dir;
  final List<String> names;

  @override
  State<BatchRenamePage> createState() => _BatchRenamePageState();
}

class _BatchRenamePageState extends State<BatchRenamePage> {
  bool _numbering = true;
  final _base = TextEditingController(text: 'Arquivo');
  final _start = TextEditingController(text: '1');
  final _find = TextEditingController(), _replace = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_base, _start, _find, _replace]) {
      c.dispose();
    }
    super.dispose();
  }

  RenameRule get _rule => _numbering
      ? NumberRule(_base.text, start: int.tryParse(_start.text) ?? 1)
      : ReplaceRule(_find.text, _replace.text);

  Future<void> _apply(List<(String, String?)> plan) async {
    setState(() => _busy = true);
    try {
      final n = await applyRename(widget.dir, widget.names, [for (final (name, _) in plan) name]);
      BrowserController.instance
        ..clearSelection()
        ..refresh();
      if (!mounted) return;
      showSnack(context, '${plural(n, 'item', 'itens')} renomeados');
      Navigator.pop(context);
    } on Exception catch (e) {
      if (mounted) showSnack(context, 'Não foi possível renomear: $e');
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = planRename(widget.names, _rule);
    final errors = plan.where((p) => p.$2 != null).length;
    final changes = [for (var i = 0; i < plan.length; i++) plan[i].$1 != widget.names[i]].where((c) => c).length;
    final scheme = Theme.of(context).colorScheme;
    void refresh(_) => setState(() {});
    return Scaffold(
      appBar: AppBar(title: Text('Renomear ${widget.names.length} itens')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: true,
                        label: Text('Numerar'),
                        icon: Icon(Icons.format_list_numbered_rounded),
                      ),
                      ButtonSegment(value: false, label: Text('Substituir'), icon: Icon(Icons.find_replace_rounded)),
                    ],
                    selected: {_numbering},
                    onSelectionChanged: (v) => setState(() => _numbering = v.first),
                  ),
                ),
                const SizedBox(height: 12),
                if (_numbering)
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _base,
                          decoration: const InputDecoration(labelText: 'Nome base'),
                          onChanged: refresh,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _start,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Início'),
                          onChanged: refresh,
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _find,
                          decoration: const InputDecoration(labelText: 'Localizar'),
                          onChanged: refresh,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _replace,
                          decoration: const InputDecoration(labelText: 'Substituir por'),
                          onChanged: refresh,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: plan.length,
              itemBuilder: (context, i) {
                final (name, error) = plan[i];
                return ListTile(
                  dense: true,
                  leading: FileIcon(path: joinPath(widget.dir, widget.names[i]), isDir: false, size: 36),
                  title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    error ?? widget.names[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: error != null ? scheme.error : null),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy || errors > 0 || changes == 0 ? null : () => _apply(plan),
                  icon: const Icon(Icons.drive_file_rename_outline_rounded),
                  label: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      errors > 0
                          ? 'Corrija ${plural(errors, 'nome', 'nomes')}'
                          : 'Renomear ${plural(changes, 'item', 'itens')}',
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
