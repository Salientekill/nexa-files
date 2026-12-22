import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/batch_rename.dart';
import '../../core/fs.dart';
import '../browser/browser_controller.dart';
import '../widgets/common.dart';
import '../../l10n/l10n.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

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
  final _base = TextEditingController(text: currentL10n.toolsDefaultBaseName);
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

  static Future<int> _rename(String dir, List<String> from, List<String> to) async {
    final n = await applyRename(dir, from, to);
    AppState.instance.pathsMoved({
      for (var i = 0; i < from.length; i++)
        if (from[i] != to[i]) joinPath(dir, from[i]): joinPath(dir, to[i]),
    });
    BrowserController.instance.refresh();
    return n;
  }

  Future<void> _apply(List<(String, String?)> plan) async {
    setState(() => _busy = true);
    try {
      final names = [for (final (name, _) in plan) name];
      final n = await _rename(widget.dir, widget.names, names);
      BrowserController.instance.clearSelection();
      if (!mounted) return;
      showSnack(
        context,
        context.l10n.toolsItemsRenamed(n),
        action: n == 0
            ? null
            : (
                context.l10n.viewerUndo,
                // Falhou (algum já mudou de novo): applyRename desfaz a si mesmo e tudo fica como está.
                () => _rename(widget.dir, names, widget.names).then((_) {}, onError: (Object e) => debugPrint('$e')),
              ),
      );
      Navigator.pop(context);
    } on Exception catch (e) {
      if (mounted) showSnack(context, context.l10n.toolsRenameFailed(describeError(e)));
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

    final l10n = context.l10n;
    return Column(
      children: [
        TextField(
          controller: _template,
          decoration: InputDecoration(labelText: l10n.toolsTemplateLabel),
          onChanged: refresh,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (token, label) in [
              ('{nome}', l10n.toolsTokenName),
              ('{n}', l10n.toolsTokenCounter),
              ('{data}', l10n.toolsTokenDate),
              ('{ext}', l10n.toolsTokenExt),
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
                decoration: InputDecoration(labelText: l10n.toolsStart),
                onChanged: refresh,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _pad,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.toolsDigits),
                onChanged: refresh,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<NameCase>(
                initialValue: _case,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.toolsLetterCase),
                items: [for (final c in NameCase.values) DropdownMenuItem(value: c, child: Text(c.label))],
                onChanged: (v) => setState(() => _case = v ?? NameCase.keep),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Checkbox(value: _changeExt, onChanged: (v) => setState(() => _changeExt = v ?? false)),
            Text(l10n.toolsChangeExt),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _ext,
                enabled: _changeExt,
                decoration: InputDecoration(hintText: l10n.toolsExtHint, isDense: true),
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
    final l10n = context.l10n;
    void refresh(_) => setState(() {});
    return Scaffold(
      appBar: AppBar(title: Text(l10n.toolsRenameItems(widget.names.length))),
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
                    segments: [
                      ButtonSegment(
                        value: _Mode.number,
                        label: Text(l10n.toolsModeNumber),
                        icon: const LineIcon(Icons.format_list_numbered_rounded),
                      ),
                      ButtonSegment(
                        value: _Mode.replace,
                        label: Text(l10n.replace),
                        icon: const LineIcon(Icons.find_replace_rounded),
                      ),
                      ButtonSegment(
                        value: _Mode.template,
                        label: Text(l10n.toolsModeTemplate),
                        icon: const LineIcon(Icons.tune_rounded),
                      ),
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
                          decoration: InputDecoration(labelText: l10n.toolsBaseName),
                          onChanged: refresh,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _start,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(labelText: l10n.toolsStart),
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
                          decoration: InputDecoration(labelText: l10n.toolsFind),
                          onChanged: refresh,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _replace,
                          decoration: InputDecoration(labelText: l10n.toolsReplaceWith),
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
                  icon: const LineIcon(Icons.drive_file_rename_outline_rounded),
                  label: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(errors > 0 ? l10n.toolsFixNames(errors) : l10n.toolsRenameItems(changes)),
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
