import 'dart:io';

// O flutter_quill desenha com o tema do material antigo (separado do material_ui): sem um Theme
// dele, o editor sai claro no tema escuro. Por isso este import, só para o tema do editor.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy;
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/docx.dart';
import '../../core/fs.dart';
import '../browser/browser_controller.dart';
import '../vault/vault_open.dart';
import '../widgets/common.dart';
import '../../l10n/l10n.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// DOCX -> Delta do Quill (texto com atributos; o "\n" de cada parágrafo leva título/lista/alinhamento).
Delta docxToDelta(DocxDocument doc) {
  final d = Delta();
  for (final p in doc.paragraphs) {
    for (final r in p.runs) {
      final attrs = <String, dynamic>{
        if (r.bold) 'bold': true,
        if (r.italic) 'italic': true,
        if (r.underline) 'underline': true,
        if (r.strike) 'strike': true,
      };
      // Quebra de linha dentro do parágrafo (w:br) vira espaço: no Quill "\n" é fim de parágrafo.
      d.insert(r.text.replaceAll('\n', ' '), attrs.isEmpty ? null : attrs);
    }
    final block = <String, dynamic>{
      if (p.heading > 0) 'header': p.heading,
      if (p.list != null) 'list': p.list,
      if (p.align != null) 'align': p.align,
    };
    d.insert('\n', block.isEmpty ? null : block);
  }
  if (d.isEmpty) d.insert('\n');
  return d;
}

/// Delta do Quill -> DOCX.
DocxDocument deltaToDocx(Delta delta) {
  final paragraphs = <DocxParagraph>[];
  var runs = <DocxRun>[];
  for (final op in delta.toList()) {
    final data = op.data;
    if (data is! String) continue; // imagens/embeds não são suportados no DOCX simples
    final a = op.attributes ?? const <String, dynamic>{};
    final pieces = data.split('\n');
    for (var i = 0; i < pieces.length; i++) {
      if (pieces[i].isNotEmpty) {
        runs.add(
          DocxRun(
            pieces[i],
            bold: a['bold'] == true,
            italic: a['italic'] == true,
            underline: a['underline'] == true,
            strike: a['strike'] == true,
          ),
        );
      }
      if (i < pieces.length - 1) {
        final list = a['list'];
        paragraphs.add(
          DocxParagraph(
            runs,
            heading: a['header'] is int ? a['header'] as int : 0,
            list: list == 'bullet' || list == 'ordered' ? list as String : null,
            align: a['align'] is String ? a['align'] as String : null,
          ),
        );
        runs = <DocxRun>[];
      }
    }
  }
  if (runs.isNotEmpty) paragraphs.add(DocxParagraph(runs));
  return DocxDocument(paragraphs);
}

/// Editor de documentos do Word (.docx): títulos, negrito/itálico/sublinhado/tachado, listas e
/// alinhamento. Se o original tiver tabelas/imagens, avisa e salva como cópia.
class DocxEditorPage extends StatefulWidget {
  const DocxEditorPage({super.key, required this.path});
  final String path;

  @override
  State<DocxEditorPage> createState() => _DocxEditorPageState();
}

class _DocxEditorPageState extends State<DocxEditorPage> {
  QuillController? _ctrl;
  bool _lossy = false, _dirty = false, _bannerClosed = false;
  String? _error;

  Object? _saveError; // da última gravação

  Future<void> _saveForVault() async {
    if (!_dirty) return;
    await _save();
    if (_saveError case final e?) throw e; // o cofre precisa saber, para avisar
  }

  @override
  void initState() {
    super.initState();
    if (VaultOpen.contains(widget.path)) VaultOpen.unsaved.add(_saveForVault);
    _load();
  }

  @override
  void dispose() {
    VaultOpen.unsaved.remove(_saveForVault);
    _ctrl?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final file = File(widget.path);
      final doc = await file.length() == 0 ? const DocxDocument([]) : readDocx(await file.readAsBytes());
      final ctrl = QuillController(
        document: Document.fromDelta(docxToDelta(doc)),
        selection: const TextSelection.collapsed(offset: 0),
      );
      ctrl.document.changes.listen((_) {
        if (!_dirty && mounted) setState(() => _dirty = true);
      });
      if (!mounted) return ctrl.dispose();
      setState(() {
        _ctrl = ctrl;
        _lossy = doc.lossy;
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = context.l10n.editorOpenDocFailed(describeError(e)));
    }
  }

  Future<void> _save() async {
    final ctrl = _ctrl;
    if (ctrl == null) return;
    final delta = ctrl.document.toDelta(); // já: ao trancar o cofre, a tela fecha logo depois
    _saveError = null;
    var target = widget.path;
    if (_lossy) {
      final name = baseName(widget.path).replaceAll(RegExp(r'\.docx$', caseSensitive: false), '');
      target = await uniquePath(parentOf(widget.path), '${currentL10n.editorEditedFileName(name)}.docx');
    }
    try {
      final tmp = '$target.nexa-tmp'; // grava ao lado e troca: falha no meio não estraga o original
      await File(tmp).writeAsBytes(writeDocx(deltaToDocx(delta)), flush: true);
      await File(tmp).rename(target);
      BrowserController.instance.refresh();
      if (!mounted) return;
      setState(() => _dirty = false);
      showSnack(context, context.l10n.editorSavedTo(AppState.instance.friendlyPath(target)));
    } on FileSystemException catch (e) {
      _saveError = e;
      if (mounted) showSnack(context, context.l10n.editorSaveFailed(e.message));
    }
  }

  Future<void> _onPop(bool didPop) async {
    if (didPop) return;
    final nav = Navigator.of(context);
    final l10n = context.l10n;
    final discard = await confirm(
      context,
      l10n.editorDiscardTitle,
      l10n.editorDiscardMessage,
      ok: l10n.editorDiscard,
      cancel: l10n.cancel,
      destructive: true,
    );
    if (discard) {
      setState(() => _dirty = false);
      nav.pop();
    }
  }

  legacy.ThemeData _legacyTheme(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return legacy.ThemeData(
      useMaterial3: true,
      colorScheme: legacy.ColorScheme.fromSeed(seedColor: s.primary, brightness: s.brightness),
      scaffoldBackgroundColor: s.surface,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl;
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) => _onPop(didPop),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            baseName(widget.path) + (_dirty ? ' •' : ''),
            style: const TextStyle(fontSize: 17),
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              tooltip: context.l10n.save,
              icon: const LineIcon(Icons.save_rounded),
              onPressed: ctrl != null && _dirty ? _save : null,
            ),
          ],
        ),
        body: _error != null
            ? EmptyState(icon: Icons.description_rounded, title: _error!)
            : ctrl == null
            ? const Center(child: CircularProgressIndicator())
            : legacy.Theme(
                data: _legacyTheme(context),
                child: Column(
                  children: [
                    if (_lossy && !_bannerClosed)
                      MaterialBanner(
                        content: Text(context.l10n.editorDocxLossy),
                        leading: const LineIcon(Icons.info_outline_rounded),
                        actions: [
                          TextButton(
                            onPressed: () => setState(() => _bannerClosed = true),
                            child: Text(context.l10n.ok),
                          ),
                        ],
                      ),
                    QuillSimpleToolbar(
                      controller: ctrl,
                      config: const QuillSimpleToolbarConfig(
                        multiRowsDisplay: false,
                        showFontFamily: false,
                        showFontSize: false,
                        showSmallButton: false,
                        showInlineCode: false,
                        showColorButton: false,
                        showBackgroundColorButton: false,
                        showListCheck: false,
                        showCodeBlock: false,
                        showQuote: false,
                        showIndent: false,
                        showLink: false,
                        showSearchButton: false,
                        showSubscript: false,
                        showSuperscript: false,
                        showAlignmentButtons: true,
                        showLeftAlignment: false,
                      ),
                    ),
                    Divider(height: 1, color: scheme.outlineVariant),
                    Expanded(
                      child: Container(
                        color: scheme.surface,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: QuillEditor.basic(
                          controller: ctrl,
                          config: QuillEditorConfig(placeholder: context.l10n.editorStartWriting),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
