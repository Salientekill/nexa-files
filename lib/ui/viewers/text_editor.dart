import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../widgets/common.dart';

const _maxEditableBytes = 2 * 1024 * 1024;

/// Visualiza e edita arquivos de texto (até 2 MB). Pergunta antes de sair com alterações.
/// [copyTo]: arquivo recebido de outro app (cópia temporária) — abre só para leitura e oferece
/// "Salvar cópia" nessa pasta.
class TextEditor extends StatefulWidget {
  const TextEditor({super.key, required this.path, this.copyTo});
  final String path;
  final String? copyTo;

  @override
  State<TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<TextEditor> {
  final _ctrl = TextEditingController();
  String _saved = '';
  String? _error;
  bool _loading = true;
  bool _wrap = true;

  bool get _dirty => _ctrl.text != _saved;

  @override
  void initState() {
    super.initState();
    _load();
    _ctrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final f = File(widget.path);
      if (await f.length() > _maxEditableBytes) {
        _error = 'Arquivo grande demais para o editor (máximo 2 MB).';
      } else {
        // allowMalformed: um byte inválido não impede de ler o resto do arquivo.
        _saved = utf8.decode(await f.readAsBytes(), allowMalformed: true);
        _ctrl.text = _saved;
      }
    } on FileSystemException catch (e) {
      _error = 'Não foi possível abrir: ${e.message}';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveCopy() async {
    try {
      await Directory(widget.copyTo!).create(recursive: true);
      final target = await uniquePath(widget.copyTo!, baseName(widget.path));
      await File(widget.path).copy(target);
      if (mounted) showSnack(context, 'Cópia salva em ${AppState.instance.friendlyPath(target)}');
    } on FileSystemException catch (e) {
      if (mounted) showSnack(context, 'Falha ao salvar: ${e.message}');
    }
  }

  Future<void> _save() async {
    try {
      await File(widget.path).writeAsString(_ctrl.text, flush: true);
      setState(() => _saved = _ctrl.text);
      if (mounted) showSnack(context, 'Salvo');
    } on FileSystemException catch (e) {
      if (mounted) showSnack(context, 'Falha ao salvar: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        final discard = await confirm(
          context,
          'Descartar alterações?',
          'As mudanças não salvas serão perdidas.',
          ok: 'Descartar',
          destructive: true,
        );
        if (discard) {
          _ctrl.text = _saved;
          nav.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(baseName(widget.path) + (_dirty ? ' •' : ''), style: const TextStyle(fontSize: 18)),
          actions: [
            IconButton(
              tooltip: _wrap ? 'Sem quebra de linha' : 'Quebrar linhas',
              icon: Icon(_wrap ? Icons.wrap_text_rounded : Icons.notes_rounded),
              onPressed: () => setState(() => _wrap = !_wrap),
            ),
            if (widget.copyTo != null)
              IconButton(tooltip: 'Salvar cópia', icon: const Icon(Icons.save_alt_rounded), onPressed: _saveCopy)
            else
              IconButton(tooltip: 'Salvar', icon: const Icon(Icons.save_rounded), onPressed: _dirty ? _save : null),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? EmptyState(icon: Icons.text_snippet_rounded, title: _error!)
            : _editor(scheme),
      ),
    );
  }

  Widget _editor(ColorScheme scheme) {
    final field = TextField(
      controller: _ctrl,
      readOnly: widget.copyTo != null,
      maxLines: null,
      expands: _wrap,
      keyboardType: TextInputType.multiline,
      style: const TextStyle(fontFamily: 'monospace', fontSize: 14, height: 1.4),
      decoration: const InputDecoration(filled: false, border: InputBorder.none, contentPadding: EdgeInsets.all(16)),
    );
    if (_wrap) return field;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(width: 2000, child: SingleChildScrollView(child: field)),
    );
  }
}
