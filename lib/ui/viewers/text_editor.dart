import 'dart:convert';
import 'dart:io';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../editors/code_languages.dart';
import '../editors/editor_menu.dart';
import '../editors/find_panel.dart';
import '../editors/markdown_style.dart';
import '../widgets/common.dart';

const _maxEditableBytes = 5 * 1024 * 1024;

/// Editor de texto e código: números de linha, destaque de sintaxe (~30 linguagens), localizar e
/// substituir, desfazer/refazer, tamanho da fonte e pré-visualização de Markdown.
/// Pergunta antes de sair com alterações.
/// [copyTo]: arquivo recebido de outro app (cópia temporária): abre só para leitura e oferece
/// "Salvar cópia" nessa pasta.
class TextEditor extends StatefulWidget {
  const TextEditor({super.key, required this.path, this.copyTo});
  final String path;
  final String? copyTo;

  @override
  State<TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<TextEditor> {
  final _ctrl = CodeLineEditingController();
  late final _find = CodeFindController(_ctrl);
  late final _language = languageFor(extensionOf(widget.path));
  late final bool _isMarkdown = _language?.$1 == 'Markdown';
  String _saved = '';
  // Formato original, devolvido ao salvar: o editor trabalha só com LF e sem BOM.
  bool _crlf = false, _bom = false;
  String? _error;
  bool _loading = true, _preview = false, _dirty = false, _canUndo = false, _canRedo = false;
  // Valores iniciais vêm das Configurações; o menu muda só o arquivo aberto.
  bool _wrap = AppState.instance.settings.editorWrap;
  double _fontSize = AppState.instance.settings.editorFontSize.toDouble();

  bool get _readOnly => widget.copyTo != null;

  @override
  void initState() {
    super.initState();
    _load();
    _ctrl.addListener(_onChanged);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onChanged);
    _find.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged() {
    // O controlador também avisa mudanças de seleção: só redesenha quando algo da barra muda.
    final dirty = _ctrl.text != _saved;
    final undo = _ctrl.canUndo, redo = _ctrl.canRedo;
    if (dirty == _dirty && undo == _canUndo && redo == _canRedo) return;
    setState(() {
      _dirty = dirty;
      _canUndo = undo;
      _canRedo = redo;
    });
  }

  // Criado uma vez por tema: um objeto novo a cada redesenho refaria o destaque do arquivo inteiro.
  CodeHighlightTheme? _codeTheme;
  bool? _codeThemeDark;

  CodeHighlightTheme? _themeFor(bool dark) {
    final lang = _language;
    if (lang == null) return null;
    if (_codeThemeDark != dark) {
      _codeThemeDark = dark;
      _codeTheme = CodeHighlightTheme(
        // O re_highlight registra os nomes em minúsculas.
        languages: {lang.$1.toLowerCase(): CodeHighlightThemeMode(mode: lang.$2)},
        theme: dark ? atomOneDarkTheme : atomOneLightTheme,
      );
    }
    return _codeTheme;
  }

  Future<void> _load() async {
    try {
      final f = File(widget.path);
      if (await f.length() > _maxEditableBytes) {
        _error = 'Arquivo grande demais para o editor (máximo 5 MB).';
      } else {
        // allowMalformed: um byte inválido não impede de ler o resto do arquivo.
        var raw = utf8.decode(await f.readAsBytes(), allowMalformed: true);
        _bom = raw.startsWith('﻿');
        if (_bom) raw = raw.substring(1);
        _crlf = raw.contains('\r\n');
        _ctrl.text = raw.replaceAll('\r\n', '\n');
        _ctrl.clearHistory(); // "desfazer" não pode voltar ao editor vazio
        _saved = _ctrl.text;
        _preview = _isMarkdown && _readOnly;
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
    final text = _ctrl.text;
    final out = '${_bom ? '﻿' : ''}${_crlf ? text.replaceAll('\n', '\r\n') : text}';
    try {
      await File(widget.path).writeAsString(out, flush: true);
      setState(() {
        _saved = text;
        _dirty = false;
      });
      if (mounted) showSnack(context, 'Salvo');
    } on FileSystemException catch (e) {
      if (mounted) showSnack(context, 'Falha ao salvar: ${e.message}');
    }
  }

  Future<void> _onPop(bool didPop) async {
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
      setState(() => _dirty = false);
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) => _onPop(didPop),
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                baseName(widget.path) + (_dirty ? ' •' : ''),
                style: const TextStyle(fontSize: 17),
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                [_language?.$1 ?? 'Texto', if (_readOnly) 'somente leitura'].join(' • '),
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          actions: _loading || _error != null ? null : _actions(),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? EmptyState(icon: Icons.text_snippet_rounded, title: _error!)
            : _preview
            ? Markdown(
                data: _ctrl.text,
                selectable: true,
                styleSheet: markdownStyle(context),
                // Imagem da internet num .md recebido avisaria o autor de que o arquivo foi aberto (e de onde).
                imageBuilder: (uri, title, alt) => uri.isScheme('http') || uri.isScheme('https')
                    ? Text('🖼 ${alt ?? title ?? 'imagem da internet (bloqueada)'}')
                    : Image.file(File(uri.toFilePath()), errorBuilder: (_, _, _) => Text('🖼 ${alt ?? ''}')),
                padding: const EdgeInsets.all(20),
              )
            : _editor(),
      ),
    );
  }

  List<Widget> _actions() => [
    if (!_readOnly && !_preview) ...[
      IconButton(tooltip: 'Desfazer', icon: const Icon(Icons.undo_rounded), onPressed: _canUndo ? _ctrl.undo : null),
      IconButton(tooltip: 'Refazer', icon: const Icon(Icons.redo_rounded), onPressed: _canRedo ? _ctrl.redo : null),
    ],
    if (_isMarkdown)
      IconButton(
        tooltip: _preview ? 'Editar' : 'Pré-visualizar',
        icon: Icon(_preview ? Icons.edit_rounded : Icons.visibility_rounded),
        onPressed: () => setState(() => _preview = !_preview),
      ),
    if (_readOnly)
      IconButton(tooltip: 'Salvar cópia', icon: const Icon(Icons.save_alt_rounded), onPressed: _saveCopy)
    else
      IconButton(tooltip: 'Salvar', icon: const Icon(Icons.save_rounded), onPressed: _dirty ? _save : null),
    PopupMenuButton<String>(
      onSelected: (v) => switch (v) {
        'find' => _find.findMode(),
        'replace' => _find.replaceMode(),
        'wrap' => setState(() => _wrap = !_wrap),
        'bigger' => setState(() => _fontSize = (_fontSize + 2).clamp(10, 32)),
        'smaller' => setState(() => _fontSize = (_fontSize - 2).clamp(10, 32)),
        _ => null,
      },
      itemBuilder: (_) => [
        if (!_preview)
          const PopupMenuItem(
            value: 'find',
            child: ListTile(leading: Icon(Icons.search_rounded), title: Text('Localizar')),
          ),
        if (!_preview && !_readOnly)
          const PopupMenuItem(
            value: 'replace',
            child: ListTile(leading: Icon(Icons.find_replace_rounded), title: Text('Substituir')),
          ),
        PopupMenuItem(
          value: 'wrap',
          child: ListTile(
            leading: Icon(_wrap ? Icons.notes_rounded : Icons.wrap_text_rounded),
            title: Text(_wrap ? 'Sem quebra de linha' : 'Quebrar linhas'),
          ),
        ),
        const PopupMenuItem(
          value: 'bigger',
          child: ListTile(leading: Icon(Icons.text_increase_rounded), title: Text('Aumentar fonte')),
        ),
        const PopupMenuItem(
          value: 'smaller',
          child: ListTile(leading: Icon(Icons.text_decrease_rounded), title: Text('Diminuir fonte')),
        ),
      ],
    ),
  ];

  Widget _editor() {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CodeEditor(
      controller: _ctrl,
      findController: _find,
      readOnly: _readOnly,
      autofocus: false,
      wordWrap: _wrap,
      style: CodeEditorStyle(
        fontSize: _fontSize,
        fontFamily: 'monospace',
        backgroundColor: scheme.surface,
        textColor: scheme.onSurface,
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: .3),
        cursorLineColor: scheme.surfaceContainerLow,
        codeTheme: _themeFor(dark),
      ),
      indicatorBuilder: (context, editing, chunk, notifier) => Row(
        children: [
          if (AppState.instance.settings.editorLineNumbers)
            DefaultCodeLineNumber(controller: editing, notifier: notifier),
          DefaultCodeChunkIndicator(width: 18, controller: chunk, notifier: notifier),
        ],
      ),
      findBuilder: (context, controller, readOnly) => FindPanel(controller: controller, readOnly: readOnly),
      toolbarController: EditorMenu(readOnly: _readOnly),
      padding: const EdgeInsets.only(right: 12, top: 8, bottom: 48),
    );
  }
}
