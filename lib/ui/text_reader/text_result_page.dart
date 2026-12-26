import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/fs.dart';
import '../../core/platform_bridge.dart' show scanMedia;
import '../../core/storage_index_service.dart';
import '../../core/text_finds.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/folder_picker_page.dart';
import '../widgets/line_icon.dart';
import 'reader_common.dart';

/// O texto lido, para corrigir, copiar um trecho, compartilhar ou salvar em .txt.
class TextResultPage extends StatefulWidget {
  const TextResultPage({super.key, required this.text, required this.name, this.title, this.dir});
  final String? title; // padrão: "Texto da foto"
  final String text;
  final String name; // do .txt, sem a extensão
  final String? dir; // onde o seletor de pasta abre

  @override
  State<TextResultPage> createState() => _TextResultPageState();
}

class _TextResultPageState extends State<TextResultPage> {
  late final _text = _MarkedText(widget.text);
  late String _kept = widget.text; // o que já foi copiado, enviado ou salvo

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    _kept = _text.text;
    await SharePlus.instance.share(ShareParams(text: _text.text));
  }

  Future<void> _save() async {
    final l = context.l10n, text = _text.text;
    final dir = await pickFolder(context, title: l.scanSaveWhere, start: widget.dir);
    if (dir == null || !mounted) return;
    try {
      final out = await uniquePath(dir, '${widget.name}.txt');
      await writeAtomic(out, utf8.encode(text));
      _kept = text;
      await scanMedia([out]);
      StorageIndexService.instance.markDirty([out]);
      BrowserController.instance.refresh();
      if (mounted) showSnack(context, l.readerSaved(baseName(out)));
    } on Object catch (e) {
      if (mounted) showSnack(context, l.uiErrorWith(describeError(e)));
    }
  }

  Future<void> _leave() async {
    final l = context.l10n, nav = Navigator.of(context);
    if (await confirm(context, l.photoAiLeaveTitle, l.readerLeaveBody, ok: l.readerLeave)) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: _text,
      builder: (context, _) {
        final text = _text.text, empty = text.trim().isEmpty;
        return PopScope(
          canPop: text == _kept || text == widget.text || empty,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _leave();
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(widget.title ?? l.readerTextTitle),
              actions: [
                IconButton(
                  tooltip: l.share,
                  icon: const LineIcon(Icons.share_rounded),
                  onPressed: empty ? null : _share,
                ),
              ],
            ),
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: TextField(
                        controller: _text,
                        expands: true,
                        maxLines: null,
                        textAlignVertical: TextAlignVertical.top,
                        style: const TextStyle(fontSize: 15, height: 1.6),
                        decoration: InputDecoration(
                          fillColor: scheme.surfaceContainerLow,
                          contentPadding: const EdgeInsets.all(18),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(color: scheme.outlineVariant),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(color: scheme.primary),
                          ),
                        ),
                      ),
                    ),
                  ),
                  FindChips(_text.finds),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: Row(
                      spacing: 12,
                      children: [
                        Expanded(
                          child: ReaderButton(
                            label: l.readerSaveTxt,
                            icon: Icons.description_rounded,
                            onPressed: empty ? null : _save,
                          ),
                        ),
                        Expanded(
                          child: CopyButton(
                            label: l.readerCopyAll,
                            text: text,
                            onCopied: () => setState(() => _kept = text),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Campo de texto que colore telefone, link e e-mail.
class _MarkedText extends TextEditingController {
  _MarkedText(String text) : super(text: text);
  String? _of;
  List<TextFind> _finds = const [];

  List<TextFind> get finds {
    if (_of != text) {
      _of = text;
      _finds = findInText(text);
    }
    return _finds;
  }

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final marks = [
      for (final f in finds)
        if (f.kind != FindKind.boleto && text.contains(f.shown)) (text.indexOf(f.shown), f.shown.length),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    // Enquanto o teclado compõe uma palavra, o sublinhado dele é que vale.
    if (marks.isEmpty || value.isComposingRangeValid && withComposing) {
      return super.buildTextSpan(context: context, style: style, withComposing: withComposing);
    }
    final color = TextStyle(color: Theme.of(context).colorScheme.primary), out = <TextSpan>[];
    var at = 0;
    for (final (start, length) in marks) {
      if (start < at) continue; // um dentro do outro (o site dentro do e-mail)
      out
        ..add(TextSpan(text: text.substring(at, start)))
        ..add(TextSpan(text: text.substring(start, start + length), style: color));
      at = start + length;
    }
    return TextSpan(
      style: style,
      children: [
        ...out,
        TextSpan(text: text.substring(at)),
      ],
    );
  }
}
