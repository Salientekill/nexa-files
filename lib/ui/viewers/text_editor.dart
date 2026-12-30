import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/text_encoding.dart';
import '../../l10n/l10n.dart';
import '../editors/bracket_match.dart';
import '../editors/code_languages.dart';
import '../editors/editor_commands.dart';
import '../editors/editor_menu.dart';
import '../editors/find_panel.dart';
import '../editors/markdown_style.dart';
import '../editors/problems.dart';
import '../editors/problems_view.dart';
import '../editors/project_panel.dart';
import '../editors/quick_keys.dart';
import '../editors/ts_check.dart';
import '../editors/word_complete.dart';
import '../vault/vault_open.dart';
import '../print/print_flow.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

const _maxEditableBytes = 5 * 1024 * 1024;

/// Editor de texto e código: números de linha, destaque de sintaxe (~30 linguagens), localizar e
/// substituir, desfazer/refazer, tamanho da fonte e pré-visualização de Markdown.
/// Pergunta antes de sair com alterações.
/// [copyTo]: arquivo recebido de outro app (cópia temporária): abre só para leitura e oferece
/// "Salvar cópia" nessa pasta.
class TextEditor extends StatefulWidget {
  const TextEditor({super.key, required this.path, this.copyTo, this.line});
  final String path;

  /// Linha (desde 0) onde o cursor começa, ex.: resultado da busca em arquivos.
  final int? line;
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
  TextEnc _enc = TextEnc.utf8;
  Uint8List _bytes = Uint8List(0); // conteúdo lido, para "Reabrir com codificação"
  bool _formatChanged = false; // codificação ou fim de linha trocados: salvar regrava mesmo sem editar
  Timer? _autoSave, _wordsTimer;
  List<Problem> _problems = const [];
  bool _tsBusy = false; // TypeScript ainda calculando: mostra "analisando…" na barra
  CodeAutocompletePromptsBuilder? _prompts; // palavras-chave da linguagem + palavras do arquivo
  String? _error;
  bool _loading = true, _preview = false, _dirty = false, _canUndo = false, _canRedo = false;
  // Valores iniciais vêm das Configurações; o menu muda só o arquivo aberto.
  bool _wrap = AppState.instance.settings.editorWrap;
  double _fontSize = AppState.instance.settings.editorFontSize.toDouble();

  bool get _readOnly => widget.copyTo != null;

  // Pasta do projeto e abas: não para cofre nem cópia temporária (listaria arquivos que não são do usuário).
  bool get _projectOk => !_readOnly && !VaultOpen.contains(widget.path) && !widget.path.startsWith('/data/');

  final _scaffold = GlobalKey<ScaffoldState>();
  bool get _hasDrawer => _projectOk && !_loading && _error == null;
  late final String? _comment = commentPrefix(_language?.$1);

  Object? _saveError; // da última gravação

  Future<void> _saveForVault() async {
    if (!_dirty || _readOnly) return;
    await _save(quiet: true);
    if (_saveError case final e?) throw e; // o cofre precisa saber, para avisar
  }

  @override
  void initState() {
    super.initState();
    if (VaultOpen.contains(widget.path)) VaultOpen.unsaved.add(_saveForVault);
    if (_projectOk) EditorSession.opened(widget.path);
    if (_tsOn) TsCheck.warmUp(); // a WebView carrega enquanto o arquivo é lido
    _load();
    _ctrl.addListener(_onChanged);
  }

  @override
  void dispose() {
    VaultOpen.unsaved.remove(_saveForVault);
    _ctrl.removeListener(_onChanged);
    _autoSave?.cancel();
    _wordsTimer?.cancel();
    _find.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged() {
    // O controlador também avisa mudanças de seleção: só redesenha quando algo da barra muda.
    final dirty = _formatChanged || _ctrl.text != _saved;
    if (dirty && !_readOnly && AppState.instance.settings.editorAutoSave) {
      _autoSave?.cancel();
      _autoSave = Timer(const Duration(seconds: 3), () => _save(quiet: true));
    }
    if (_language != null) {
      _wordsTimer?.cancel();
      _wordsTimer = Timer(const Duration(seconds: 2), () => mounted ? setState(_analyze) : null);
    }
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
        _error = currentL10n.viewerFileTooLarge;
      } else {
        _bytes = await f.readAsBytes();
        final (enc, bom) = detectEncoding(_bytes);
        _bom = bom;
        _decode(enc);
        // Cópias temporárias (item aberto de dentro de um ZIP, no cache do app) não entram nos recentes.
        if (!_readOnly && !widget.path.startsWith('/data/') && !VaultOpen.contains(widget.path)) {
          AppState.instance.addRecentFile(widget.path);
        }
        _preview = _isMarkdown && _readOnly;
        if (widget.line case final n? when n < _ctrl.lineCount) {
          _goTo((line: n, col: 0, message: '', hint: false));
        }
      }
    } on FileSystemException catch (e) {
      _error = currentL10n.viewerOpenError(e.message);
    }
    if (mounted) setState(() => _loading = false);
  }

  void _decode(TextEnc enc) {
    _enc = enc;
    final raw = decodeText(_bytes, enc);
    _crlf = raw.contains('\r\n');
    _formatChanged = false;
    _saved = raw.replaceAll('\r\n', '\n'); // antes do text=: o listener não vê o arquivo como alterado
    _ctrl.text = _saved;
    _ctrl.clearHistory(); // "desfazer" não pode voltar ao editor vazio
    _saved = _ctrl.text;
    _dirty = false;
    _analyze();
  }

  /// Palavras do autocompletar e problemas: refeitos ao abrir e 2 s depois de parar de digitar.
  void _analyze() {
    _refreshWords();
    final l = currentL10n;
    // shortcut: roda na thread da tela; num JSON de 5 MB leva ~100 ms a cada pausa. Mover para isolate se pesar.
    _problems = findProblems(_ctrl.text, _language?.$1, extensionOf(widget.path), (
      unclosed: (b) => l.editorUnclosed(b),
      unexpected: (b) => l.editorUnexpected(b),
    ));
    _tsBusy = false;
    if (_tsOn && _ctrl.text.length <= TsCheck.maxChars) {
      final text = _ctrl.text, brackets = _problems;
      _tsBusy = true;
      TsCheck.check(widget.path, text).then(
        (ts) {
          // Resposta velha (o texto mudou enquanto o TypeScript calculava): a próxima análise traz a certa.
          if (mounted && _ctrl.text == text) {
            setState(() {
              _problems = mergeProblems(brackets, ts);
              _tsBusy = false;
            });
          }
        },
        onError: (Object e) {
          debugPrint('Análise do TypeScript falhou: $e');
          if (mounted) setState(() => _tsBusy = false);
        },
      );
    }
  }

  bool get _tsOn => TsCheck.supported && (_language?.$1 == 'JavaScript' || _language?.$1 == 'TypeScript');

  void _goTo(Problem p) {
    _ctrl.selection = CodeLineSelection.collapsed(index: p.line, offset: p.col);
    _ctrl.makeCursorCenterIfInvisible();
  }

  void _refreshWords() {
    final lang = _language;
    if (lang == null || _readOnly) return; // texto comum: sugestão no meio de frases mais atrapalha
    _prompts = DefaultCodeAutocompletePromptsBuilder(
      language: lang.$2,
      directPrompts: [for (final w in fileWords(_ctrl.text)) CodeKeywordPrompt(word: w)],
    );
  }

  Future<void> _chooseEncoding() async {
    final picked = await showDialog<TextEnc>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(context.l10n.viewerEncoding),
        children: [
          for (final e in TextEnc.values)
            ListTile(
              leading: LineIcon(e == _enc ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded),
              title: Text(e.label),
              onTap: () => Navigator.pop(ctx, e),
            ),
        ],
      ),
    );
    if (picked == null || picked == _enc || !mounted) return;
    // Sem alterações: relê o arquivo nessa codificação. Com alterações: só vale ao salvar.
    final utf16 = picked == TextEnc.utf16le || picked == TextEnc.utf16be;
    if (!_dirty) {
      setState(() {
        _decode(picked);
        _bom = utf16 || (_bom && picked == TextEnc.utf8);
      });
      return;
    }
    setState(() {
      _enc = picked;
      _bom = utf16 || (_bom && picked == TextEnc.utf8);
      _formatChanged = true;
      _dirty = true;
    });
    showSnack(context, context.l10n.viewerWillSaveAs(picked.label));
  }

  void _toggleLineEnding() {
    setState(() {
      _crlf = !_crlf;
      _formatChanged = true;
    });
    _onChanged();
  }

  Future<void> _goToLine() async {
    final total = _ctrl.lineCount;
    final text = await promptText(
      context,
      context.l10n.viewerGoToLine,
      label: context.l10n.viewerLineRange(total),
      validate: (v) {
        final n = int.tryParse(v.trim());
        return n == null || n < 1 || n > total ? context.l10n.viewerEnterNumberRange(total) : null;
      },
    );
    final n = int.tryParse(text?.trim() ?? '');
    if (n == null) return;
    _ctrl.selection = CodeLineSelection.collapsed(index: n - 1, offset: 0);
    _ctrl.makeCursorCenterIfInvisible();
  }

  Future<void> _recentFiles() async {
    final files = AppState.instance.recentFiles.where((p) => p != widget.path && File(p).existsSync()).toList();
    if (files.isEmpty) return showSnack(context, context.l10n.viewerNoRecent);
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            SectionHeader(ctx.l10n.viewerRecent),
            for (final p in files)
              ListTile(
                leading: FileIcon(path: p, isDir: false, size: 36),
                title: Text(baseName(p), maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(AppState.instance.friendlyPath(p), maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.pop(ctx, p),
              ),
          ],
        ),
      ),
    );
    if (picked != null) await _switchTo(picked);
  }

  /// Troca de arquivo (aba, projeto, busca): salva o atual antes; sem salvar, fica nele.
  Future<void> _switchTo(String path, {int? line}) async {
    if (!mounted) return;
    if (path == widget.path) {
      if (line != null) _goTo((line: line, col: 0, message: '', hint: false));
      return;
    }
    if (_dirty) await _save(quiet: true);
    if (!mounted || _dirty) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => TextEditor(path: path, line: line),
      ),
    );
  }

  Future<void> _closeTab(String path) async {
    EditorSession.open.remove(path);
    if (path != widget.path) return setState(() {});
    if (EditorSession.open.isNotEmpty) return _switchTo(EditorSession.open.last);
    if (_dirty) await _save(quiet: true);
    if (mounted && !_dirty) Navigator.of(context).pop();
  }

  String get _root => EditorSession.root ?? parentOf(widget.path);

  Future<void> _quickOpen() async {
    if (!_projectOk) return;
    final p = await showQuickOpen(context, _root);
    if (p != null) await _switchTo(p);
  }

  Future<void> _searchFiles() async {
    if (!_projectOk) return;
    final h = await showSearchInFiles(context, _root);
    if (h != null) await _switchTo(h.path, line: h.line);
  }

  Map<String, void Function()> get _ctrlActions => editorCtrlActions(
    _ctrl,
    comment: _comment,
    screen: {
      's': _save,
      'f': _find.findMode,
      if (!_readOnly) 'h': _find.replaceMode,
      'g': _goToLine,
      if (_projectOk) 'p': _quickOpen,
    },
  );

  void _showShortcuts() {
    final l = context.l10n;
    final rows = [
      ('Ctrl+S', l.save),
      ('Ctrl+F', l.viewerFind),
      ('Ctrl+H', l.replace),
      ('Ctrl+G', l.viewerGoToLine),
      ('Ctrl+P', l.editorQuickOpen),
      ('Ctrl+Shift+F', l.editorSearchInFiles),
      ('Ctrl+/', l.editorToggleComment),
      ('Ctrl+D', l.editorDuplicateLine),
      ('Ctrl+K', l.editorDeleteLine),
      ('Ctrl+L', l.editorSelectLine),
      ('Ctrl+Z / Ctrl+Y', '${l.viewerUndo} / ${l.viewerRedo}'),
      ('Alt+↑ / Alt+↓', '↑↓'),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            SectionHeader(l.editorShortcuts),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(l.editorShortcutsHint, style: Theme.of(ctx).textTheme.bodySmall),
            ),
            for (final (k, v) in rows)
              ListTile(
                dense: true,
                title: Text(v),
                trailing: Text(k, style: const TextStyle(fontFamily: 'monospace')),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveCopy() async {
    try {
      await Directory(widget.copyTo!).create(recursive: true);
      final target = await uniquePath(widget.copyTo!, baseName(widget.path));
      await File(widget.path).copy(target);
      if (mounted) showSnack(context, context.l10n.viewerCopySaved(AppState.instance.friendlyPath(target)));
    } on FileSystemException catch (e) {
      if (mounted) showSnack(context, context.l10n.viewerSaveFailed(e.message));
    }
  }

  Future<void> _save({bool quiet = false}) async {
    _autoSave?.cancel();
    final text = _ctrl.text;
    _saveError = null;
    try {
      final bytes = encodeText(_crlf ? text.replaceAll('\n', '\r\n') : text, _enc, bom: _bom);
      await writeAtomic(widget.path, bytes);
      _bytes = bytes;
      if (!mounted) return;
      setState(() {
        _saved = text;
        _formatChanged = false;
        _dirty = _ctrl.text != text;
      });
      if (!quiet) showSnack(context, context.l10n.viewerSaved);
    } on FormatException catch (e) {
      _saveError = e;
      if (mounted) showSnack(context, context.l10n.viewerNotSavedEncoding(e.message));
    } on FileSystemException catch (e) {
      _saveError = e;
      if (mounted) showSnack(context, context.l10n.viewerSaveFailed(e.message));
    }
  }

  Future<void> _onPop(bool didPop) async {
    if (didPop) return;
    final nav = Navigator.of(context);
    if (AppState.instance.settings.editorAutoSave && !_readOnly) {
      await _save(quiet: true);
      if (!_dirty) nav.pop();
      return;
    }
    final discard = await confirm(
      context,
      context.l10n.viewerDiscardTitle,
      context.l10n.viewerDiscardBody,
      ok: context.l10n.viewerDiscard,
      destructive: true,
    );
    if (discard) {
      setState(() => _dirty = false);
      nav.pop();
    }
  }

  /// Imagem local do Markdown: caminho relativo vale a partir da pasta do .md; decodifica na largura da
  /// tela (uma foto de 50 MP decodificada inteira são ~200 MB de RAM). Esquema que não é arquivo
  /// (data:, mailto:…) fazia o toFilePath lançar exceção no meio do build.
  Widget _localImage(Uri uri, String? alt) {
    final fallback = Text('🖼 ${alt ?? ''}');
    if (uri.hasScheme && !uri.isScheme('file')) return fallback;
    final String path;
    try {
      final raw = uri.toFilePath();
      path = uri.hasScheme || File(raw).isAbsolute ? raw : joinPath(parentOf(widget.path), raw);
    } on Object {
      return fallback;
    }
    final px = (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round();
    return Image.file(File(path), cacheWidth: px, errorBuilder: (_, _, _) => fallback);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) => _onPop(didPop),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyP, control: true): _quickOpen,
          const SingleActivator(LogicalKeyboardKey.keyF, control: true, shift: true): _searchFiles,
          const SingleActivator(LogicalKeyboardKey.keyG, control: true): _goToLine,
          const SingleActivator(LogicalKeyboardKey.keyH, control: true): _find.replaceMode,
          const SingleActivator(LogicalKeyboardKey.keyD, control: true): () => _ctrlActions['d']!(),
          const SingleActivator(LogicalKeyboardKey.keyK, control: true): () => _ctrlActions['k']!(),
          const SingleActivator(LogicalKeyboardKey.keyL, control: true): () => _ctrlActions['l']!(),
        },
        child: Scaffold(
          key: _scaffold,
          drawer: _hasDrawer
              ? ProjectDrawer(
                  current: widget.path,
                  onOpen: (p) {
                    Navigator.pop(context); // fecha a gaveta
                    _switchTo(p);
                  },
                  onSearch: () {
                    Navigator.pop(context);
                    _searchFiles();
                  },
                )
              : null,
          appBar: AppBar(
            // Com a gaveta do projeto o Flutter troca a seta pelo ☰; no computador não há gesto de voltar.
            leadingWidth: _hasDrawer ? 96 : null,
            leading: _hasDrawer
                ? Row(
                    children: [
                      const BackButton(),
                      IconButton(
                        tooltip: context.l10n.editorProject,
                        icon: const LineIcon(Icons.account_tree_rounded),
                        onPressed: () => _scaffold.currentState?.openDrawer(),
                      ),
                    ],
                  )
                : null,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  baseName(widget.path) + (_dirty ? ' •' : ''),
                  style: const TextStyle(fontSize: 17),
                  overflow: TextOverflow.ellipsis,
                ),
                // Com muitos botões na barra, encolhe em vez de cortar ("JavaScript · …").
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    [
                      _language?.$1 ?? context.l10n.viewerPlainText,
                      if (!_loading && _error == null) ...[_enc.label, if (_crlf) 'CRLF' else 'LF'],
                      if (_readOnly) context.l10n.viewerReadOnly,
                      if (_tsBusy) context.l10n.editorAnalyzing,
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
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
                      ? Text('🖼 ${alt ?? title ?? context.l10n.viewerWebImageBlocked}')
                      : _localImage(uri, alt),
                  padding: const EdgeInsets.all(20),
                )
              : Column(
                  children: [
                    if (_projectOk && EditorSession.open.length > 1)
                      EditorTabs(current: widget.path, onSwitch: _switchTo, onClose: _closeTab),
                    Expanded(child: _withQuickKeys(_editor())),
                  ],
                ),
        ),
      ),
    );
  }

  List<Widget> _actions() => [
    // No Android desfazer/refazer ficam na barra de teclas (abre espaço para o nome do arquivo).
    if (!_readOnly && !_preview && !Platform.isAndroid) ...[
      IconButton(
        tooltip: context.l10n.viewerUndo,
        icon: const LineIcon(Icons.undo_rounded),
        onPressed: _canUndo ? _ctrl.undo : null,
      ),
      IconButton(
        tooltip: context.l10n.viewerRedo,
        icon: const LineIcon(Icons.redo_rounded),
        onPressed: _canRedo ? _ctrl.redo : null,
      ),
    ],
    if (_problems.isNotEmpty && !_preview)
      IconButton(
        tooltip: context.l10n.editorProblems,
        icon: Badge(
          label: Text('${_problems.length}'),
          child: LineIcon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.error),
        ),
        onPressed: () => showProblemsSheet(context, _problems, _goTo),
      ),
    if (_isMarkdown)
      IconButton(
        tooltip: _preview ? context.l10n.viewerEdit : context.l10n.viewerPreview,
        icon: LineIcon(_preview ? Icons.edit_rounded : Icons.visibility_rounded),
        onPressed: () => setState(() => _preview = !_preview),
      ),
    if (_readOnly)
      IconButton(
        tooltip: context.l10n.viewerSaveCopy,
        icon: const LineIcon(Icons.save_alt_rounded),
        onPressed: _saveCopy,
      )
    else
      IconButton(
        tooltip: context.l10n.save,
        icon: const LineIcon(Icons.save_rounded),
        onPressed: _dirty ? _save : null,
      ),
    PopupMenuButton<String>(
      onSelected: (v) => switch (v) {
        'find' => _find.findMode(),
        'replace' => _find.replaceMode(),
        'goto' => _goToLine(),
        'encoding' => _chooseEncoding(),
        'eol' => _toggleLineEnding(),
        'recent' => _recentFiles(),
        'project' => _scaffold.currentState?.openDrawer(),
        'quick' => _quickOpen(),
        'search' => _searchFiles(),
        'comment' => toggleLineComment(_ctrl, _comment!),
        'keys' => _showShortcuts(),
        'print' => printText(context, _ctrl.text, widget.path),
        'wrap' => setState(() => _wrap = !_wrap),
        'bigger' => setState(() => _fontSize = (_fontSize + 2).clamp(10, 32)),
        'smaller' => setState(() => _fontSize = (_fontSize - 2).clamp(10, 32)),
        _ => null,
      },
      itemBuilder: (_) => [
        if (!_preview)
          PopupMenuItem(
            value: 'find',
            child: ListTile(leading: const LineIcon(Icons.search_rounded), title: Text(context.l10n.viewerFind)),
          ),
        if (!_preview && !_readOnly)
          PopupMenuItem(
            value: 'replace',
            child: ListTile(leading: const LineIcon(Icons.find_replace_rounded), title: Text(context.l10n.replace)),
          ),
        if (!_preview)
          PopupMenuItem(
            value: 'goto',
            child: ListTile(
              leading: const LineIcon(Icons.low_priority_rounded),
              title: Text(context.l10n.viewerGoToLine),
            ),
          ),
        if (!_readOnly) ...[
          PopupMenuItem(
            value: 'encoding',
            child: ListTile(
              leading: const LineIcon(Icons.translate_rounded),
              title: Text(context.l10n.viewerEncoding),
              subtitle: Text(_enc.label),
            ),
          ),
          PopupMenuItem(
            value: 'eol',
            child: ListTile(
              leading: const LineIcon(Icons.keyboard_return_rounded),
              title: Text(_crlf ? context.l10n.viewerUseLf : context.l10n.viewerUseCrlf),
              subtitle: Text(_crlf ? context.l10n.viewerNowCrlf : context.l10n.viewerNowLf),
            ),
          ),
          if (_projectOk) ...[
            PopupMenuItem(
              value: 'project',
              child: ListTile(
                leading: const LineIcon(Icons.account_tree_rounded),
                title: Text(context.l10n.editorProject),
              ),
            ),
            PopupMenuItem(
              value: 'quick',
              child: ListTile(
                leading: const LineIcon(Icons.find_in_page_rounded),
                title: Text(context.l10n.editorQuickOpen),
              ),
            ),
            PopupMenuItem(
              value: 'search',
              child: ListTile(
                leading: const LineIcon(Icons.manage_search_rounded),
                title: Text(context.l10n.editorSearchInFiles),
              ),
            ),
          ],
          if (_comment != null && !_preview)
            PopupMenuItem(
              value: 'comment',
              child: ListTile(
                leading: const LineIcon(Icons.code_off_rounded),
                title: Text(context.l10n.editorToggleComment),
              ),
            ),
          PopupMenuItem(
            value: 'recent',
            child: ListTile(leading: const LineIcon(Icons.history_rounded), title: Text(context.l10n.viewerRecent)),
          ),
        ],
        if (printable([widget.path]))
          PopupMenuItem(
            value: 'print',
            child: ListTile(leading: const LineIcon(Icons.print_rounded), title: Text(context.l10n.printTitle)),
          ),
        PopupMenuItem(
          value: 'keys',
          child: ListTile(leading: const LineIcon(Icons.keyboard_rounded), title: Text(context.l10n.editorShortcuts)),
        ),
        PopupMenuItem(
          value: 'wrap',
          child: ListTile(
            leading: LineIcon(_wrap ? Icons.notes_rounded : Icons.wrap_text_rounded),
            title: Text(_wrap ? context.l10n.viewerNoWrap : context.l10n.viewerWrap),
          ),
        ),
        PopupMenuItem(
          value: 'bigger',
          child: ListTile(
            leading: const LineIcon(Icons.text_increase_rounded),
            title: Text(context.l10n.viewerFontBigger),
          ),
        ),
        PopupMenuItem(
          value: 'smaller',
          child: ListTile(
            leading: const LineIcon(Icons.text_decrease_rounded),
            title: Text(context.l10n.viewerFontSmaller),
          ),
        ),
      ],
    ),
  ];

  /// No celular, a faixa de teclas rápidas fica embaixo do editor (acima do teclado, quando aberto).
  Widget _withQuickKeys(Widget editor) {
    // shortcut: só no Android; no computador o teclado físico já tem as teclas.
    // A Column fica sempre: trocar o pai do editor quando o teclado abre o recriaria e fecharia o teclado.
    final show = !_readOnly && Platform.isAndroid; // sempre, como no Acode: também sem o teclado
    return Column(
      children: [
        Expanded(child: editor),
        if (show) QuickKeysBar(controller: _ctrl, onSave: _save, onFind: _find.findMode, ctrlActions: _ctrlActions),
      ],
    );
  }

  Widget _editor() {
    final prompts = _prompts;
    if (prompts == null) return _codeEditor();
    return CodeAutocomplete(
      viewBuilder: (context, notifier, onSelected) => WordPromptsView(notifier: notifier, onSelected: onSelected),
      promptsBuilder: prompts,
      child: _codeEditor(),
    );
  }

  Widget _codeEditor() {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CodeEditor(
      controller: _ctrl,
      commentFormatter: _comment == null ? null : DefaultCodeCommentFormatter(singleLinePrefix: _comment),
      shortcutOverrideActions: {
        CodeShortcutSaveIntent: CallbackAction<CodeShortcutSaveIntent>(onInvoke: (_) => _readOnly ? null : _save()),
      },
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
          if (_problems.isNotEmpty) ProblemDots(problems: _problems, notifier: notifier),
          BracketGuide(controller: editing, notifier: notifier),
        ],
      ),
      findBuilder: (context, controller, readOnly) =>
          FindPanel(controller: controller, readOnly: readOnly, editing: _ctrl),
      toolbarController: EditorMenu(readOnly: _readOnly),
      padding: const EdgeInsets.only(right: 12, top: 8, bottom: 48),
    );
  }
}
