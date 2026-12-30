import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/apps.dart' show openUrl;
import '../../core/format.dart';
import '../../core/photo_ai.dart';
import '../../core/photo_text.dart';
import '../../core/text_finds.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

/// O que a leitura precisa do aparelho. Os testes trocam por um leitor de mentira.
class TextReader {
  const TextReader();
  static TextReader instance = const TextReader();

  Future<int> missing() => PhotoModel.text.missing();
  Future<void> download({required void Function(double) onProgress, required bool Function() cancelled}) =>
      PhotoModel.download([PhotoModel.text], onProgress: onProgress, cancelled: cancelled);
  Future<TextEngine> open() => openTextEngine();
}

/// Na primeira vez, explica e pergunta antes de baixar o leitor. False = a pessoa não quis.
Future<bool> askTextReader(BuildContext context) async {
  final size = await TextReader.instance.missing();
  if (size == 0) return true;
  if (!context.mounted) return false;
  final l = context.l10n, scheme = Theme.of(context).colorScheme;
  return await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.readerGetTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Text(
                  l.photoAiModelBody(formatBytes(size)),
                  style: TextStyle(height: 1.45, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 18),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: ReaderButton(label: l.readerNotNow, onPressed: () => Navigator.pop(ctx, false)),
                    ),
                    Expanded(
                      child: ReaderButton(
                        label: l.photoAiModelGet,
                        icon: Icons.download_rounded,
                        main: true,
                        onPressed: () => Navigator.pop(ctx, true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ) ??
      false;
}

/// Botão arredondado do rodapé; [main] é o destacado.
class ReaderButton extends StatelessWidget {
  const ReaderButton({super.key, required this.label, this.icon, this.main = false, required this.onPressed});
  final String label;
  final IconData? icon;
  final bool main;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: const StadiumBorder(),
        backgroundColor: main ? null : scheme.surfaceContainerHigh,
        foregroundColor: main ? null : scheme.onSurface,
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (icon case final i?) LineIcon(i, size: 20),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}

Future<void> copyText(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showSnack(context, context.l10n.readerCopied);
}

/// Copia [text] e confirma no próprio botão: um aviso embaixo cobriria os botões.
class CopyButton extends StatefulWidget {
  const CopyButton({super.key, required this.label, required this.text, this.onCopied});
  final String label, text;
  final VoidCallback? onCopied;

  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton> {
  Timer? _timer;

  @override
  void didUpdateWidget(CopyButton old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _reset(); // outro texto: ainda não foi copiado
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _reset() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    widget.onCopied?.call();
    if (!mounted) return;
    _timer?.cancel();
    setState(
      () => _timer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(_reset);
      }),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: _timer != null,
    child: ReaderButton(
      label: _timer == null ? widget.label : context.l10n.readerCopied,
      icon: _timer == null ? Icons.copy_rounded : Icons.check_rounded,
      main: true,
      onPressed: widget.text.trim().isEmpty ? null : _copy,
    ),
  );
}

/// Boleto, telefone, link e e-mail achados no texto, cada um a um toque.
class FindChips extends StatelessWidget {
  const FindChips(this.finds, {super.key});
  final List<TextFind> finds;

  Future<void> _use(BuildContext context, TextFind f) async {
    if (f.kind == FindKind.boleto) {
      await Clipboard.setData(ClipboardData(text: f.value));
      if (context.mounted) showSnack(context, context.l10n.readerBoletoCopied);
      return;
    }
    try {
      await openUrl(switch (f.kind) {
        FindKind.phone => 'tel:${f.value}',
        FindKind.email => 'mailto:${f.value}',
        _ => f.value,
      });
    } on Object {
      // Sem app para abrir (tablet sem telefone): copiar ainda serve.
      if (context.mounted) await copyText(context, f.shown);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (finds.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        spacing: 8,
        children: [
          for (final f in finds)
            ActionChip(
              avatar: LineIcon(
                switch (f.kind) {
                  FindKind.boleto => Icons.receipt_long_rounded,
                  FindKind.phone => Icons.call_rounded,
                  FindKind.link => Icons.link_rounded,
                  FindKind.email => Icons.mail_rounded,
                },
                size: 18,
                color: scheme.primary,
              ),
              label: Text(f.kind == FindKind.boleto ? context.l10n.readerCopyBoleto : f.shown),
              labelStyle: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600, fontSize: 13),
              shape: const StadiumBorder(),
              side: BorderSide.none,
              color: WidgetStatePropertyAll(scheme.secondaryContainer),
              onPressed: () => _use(context, f),
            ),
        ],
      ),
    );
  }
}
