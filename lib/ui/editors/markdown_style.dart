import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';

/// Estilo do Markdown a partir do tema do app. O flutter_markdown_plus lê o tema do pacote
/// material antigo (separado do material_ui), que fica sempre claro: sem isto, texto escuro no tema escuro.
MarkdownStyleSheet markdownStyle(BuildContext context) {
  final t = Theme.of(context).textTheme;
  final s = Theme.of(context).colorScheme;
  TextStyle base(TextStyle? x) => (x ?? const TextStyle()).copyWith(color: s.onSurface);
  final mono = TextStyle(fontFamily: 'monospace', color: s.onSurface, backgroundColor: s.surfaceContainerHighest);
  final radius = BorderRadius.circular(10);
  return MarkdownStyleSheet(
    p: base(t.bodyLarge),
    a: TextStyle(color: s.primary, decoration: TextDecoration.underline),
    h1: base(t.headlineMedium).copyWith(fontWeight: FontWeight.w800),
    h2: base(t.headlineSmall).copyWith(fontWeight: FontWeight.w700),
    h3: base(t.titleLarge).copyWith(fontWeight: FontWeight.w700),
    h4: base(t.titleMedium),
    h5: base(t.titleSmall),
    h6: base(t.labelLarge),
    em: const TextStyle(fontStyle: FontStyle.italic),
    strong: const TextStyle(fontWeight: FontWeight.w700),
    del: const TextStyle(decoration: TextDecoration.lineThrough),
    code: mono,
    listBullet: base(t.bodyLarge),
    blockquote: base(t.bodyLarge).copyWith(color: s.onSurfaceVariant),
    blockquotePadding: const EdgeInsets.all(12),
    blockquoteDecoration: BoxDecoration(
      color: s.surfaceContainerLow,
      border: Border(left: BorderSide(color: s.primary, width: 4)),
    ),
    codeblockPadding: const EdgeInsets.all(12),
    codeblockDecoration: BoxDecoration(color: s.surfaceContainerHighest, borderRadius: radius),
    tableHead: base(t.bodyMedium).copyWith(fontWeight: FontWeight.w700),
    tableBody: base(t.bodyMedium),
    tableBorder: TableBorder.all(color: s.outlineVariant),
    tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: s.outlineVariant)),
    ),
    checkbox: TextStyle(color: s.primary),
  );
}
