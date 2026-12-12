import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/batch_rename.dart';
import '../../core/fs.dart';
import '../browser/browser_controller.dart';
import '../widgets/common.dart';

enum _Mode { number, replace, template }

/// Renomear vários itens de uma vez (numerar, localizar/substituir ou modelo com marcadores), com prévia.
class BatchRenamePage extends StatefulWidget {
  const BatchRenamePage({super.key, required this.dir, required this.names});
  final String dir;
  final List<String> names;

  @override
  State<BatchRenamePage> createState() => _BatchRenamePageState();
}

class _BatchRenamePageState extends State<BatchRenamePage> {
  _Mode _mode = _Mode.number;
  final _base = TextEditingController(text: 'Arquivo');
  final _template = TextEditingController(text: '{nome} {n}');
  final _pad = TextEditingController(text: '0');
  final _ext = TextEditingController();
  bool _changeExt = false;
  NameCase _case = NameCase.keep;
  List<DateTime>? _dates;
  final _start = TextEditingController(text: '1');
  final _find = TextEditingController(), _replace = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Datas de modificação para o marcador {data}.
    Future.wait([for (final n in widget.names) FileStat.stat(joinPath(widget.dir, n))]).then((st) {
      if (mounted) setState(() => _dates = [for (final s in st) s.modified]);
    });
  }

  @override
  void dispose() {
    for (final c in [_base, _start, _find, _replace, _template, _pad, _ext]) {
      c.dispose();
    }
    super.dispose();
  }

  RenameRule get _rule => switch (_mode) {
    _Mode.number => NumberRule(_base.text, start: int.tryParse(_start.text) ?? 1),
    _Mode.replace => ReplaceRule(_find.text, _replace.text),
    _Mode.template => TemplateRule(
      _template.text,
      start: int.tryParse(_start.text) ?? 1,
      pad: int.tryParse(_pad.text) ?? 0,
      nameCase: _case,
      newExt: _changeExt ? _ext.text : null,
    ),
  };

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

  Widget _templateFields(void Function(String) refresh) {
    void insert(String token) {
      final sel = _template.selection;
      final t = _template.text;
      final at = sel.isValid ? sel.start : t.length;
      final end = sel.isValid ? sel.end : t.length;
      _template.value = TextEditingValue(
        text: t.replaceRange(at, end, token),
        selection: TextSelection.collapsed(offset: at + token.length),
      );
      setState(() {});
    }

    return Column(
      children: [
        TextField(
          controller: _template,
          decoration: const InputDecoration(labelText: 'Modelo do nome'),
          onChanged: refresh,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (token, label) in const [
              ('{nome}', 'Nome original'),
              ('{n}', 'Contador'),
              ('{data}', 'Data'),
              ('{ext}', 'Extensão'),
            ])
              ActionChip(label: Text(label), onPressed: () => insert(token)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _start,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Início'),
                onChanged: refresh,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _pad,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Dígitos (0 = auto)'),
                onChanged: refresh,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<NameCase>(
                initialValue: _case,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Letras'),
                items: [for (final c in NameCase.values) DropdownMenuItem(value: c, child: Text(c.label))],
                onChanged: (v) => setState(() => _case = v ?? NameCase.keep),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Checkbox(value: _changeExt, onChanged: (v) => setState(() => _changeExt = v ?? false)),
            const Text('Trocar extensão'),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _ext,
                enabled: _changeExt,
                decoration: const InputDecoration(hintText: 'ex.: jpg (vazio tira)', isDense: true),
                onChanged: refresh,
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = planRename(widget.names, _rule, dates: _dates);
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
                  child: SegmentedButton<_Mode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: _Mode.number,
                        label: Text('Numerar'),
                        icon: Icon(Icons.format_list_numbered_rounded),
                      ),
                      ButtonSegment(
                        value: _Mode.replace,
                        label: Text('Substituir'),
                        icon: Icon(Icons.find_replace_rounded),
                      ),
                      ButtonSegment(value: _Mode.template, label: Text('Modelo'), icon: Icon(Icons.tune_rounded)),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (v) => setState(() => _mode = v.first),
                  ),
                ),
                const SizedBox(height: 12),
                if (_mode == _Mode.template)
                  _templateFields(refresh)
                else if (_mode == _Mode.number)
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
