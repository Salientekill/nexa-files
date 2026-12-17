import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../core/page_ranges.dart';
import '../../core/pdf_tools.dart';
import '../browser/browser_controller.dart';
import '../browser/entry_actions.dart' show runJobDialog;
import '../widgets/common.dart';
import '../../l10n/l10n.dart';
import '../widgets/error_text.dart';

/// Roda [work] com um diálogo "aguarde" que não fecha com o voltar. Mostra o erro, se houver.
Future<bool> _busy(BuildContext context, String title, Future<void> Function() work) async {
  final nav = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(title: Text(title), content: const LinearProgressIndicator()),
    ),
  );
  try {
    await work();
    return true;
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.toolsPdfFailed(describeError(e)));
    return false;
  } finally {
    nav.pop();
  }
}

void _done(BuildContext context, String out) {
  BrowserController.instance.refresh();
  if (context.mounted) showSnack(context, context.l10n.toolsPdfSavedTo(AppState.instance.friendlyPath(out)));
}

/// Junta os PDFs selecionados (na ordem da lista) num novo arquivo na pasta [dir].
Future<void> mergePdfsFlow(BuildContext context, List<String> paths, String dir) async {
  final name = await promptText(
    context,
    context.l10n.toolsMergePdfsTitle(paths.length),
    initial: context.l10n.toolsMergedPdfName,
    ok: context.l10n.toolsMerge,
    validate: validateName,
  );
  if (name == null || !context.mounted) return;
  final out = await uniquePath(dir, name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf');
  if (!context.mounted) return;
  if (await _busy(context, context.l10n.toolsMergingPdfs, () => mergePdfs(paths, out)) && context.mounted) {
    _done(context, out);
  }
}

/// Cria um PDF com uma página por imagem (ordem da lista), na pasta [dir].
Future<void> imagesToPdfFlow(BuildContext context, List<String> paths, String dir) async {
  final name = await promptText(
    context,
    context.l10n.toolsCreatePdfTitle(paths.length),
    initial: context.l10n.toolsNewPdfName,
    ok: context.l10n.toolsCreate,
    validate: validateName,
  );
  if (name == null || !context.mounted) return;
  final out = await uniquePath(dir, name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf');
  if (!context.mounted) return;
  final job = prepareImagesJob(paths, (_) {});
  if (!await runJobDialog(context, context.l10n.toolsPreparingImages, job) || !context.mounted) return;
  final images = await job.result;
  if (!context.mounted) return;
  if (await _busy(context, context.l10n.toolsCreatingPdf, () => imagesToPdf(images, out)) && context.mounted) {
    _done(context, out);
  }
}

/// Pede um intervalo ("1-3, 5") e salva essas páginas num PDF novo ao lado do original.
Future<void> extractPagesFlow(BuildContext context, String path, int pageCount) async {
  final text = await promptText(
    context,
    context.l10n.toolsExtractTitle(pageCount),
    label: context.l10n.toolsPagesLabel,
    ok: context.l10n.toolsExtract,
    validate: (t) {
      try {
        parsePageRanges(t, pageCount);
        return null;
      } on FormatException catch (e) {
        return e.message;
      }
    },
  );
  if (text == null || !context.mounted) return;
  final pages = parsePageRanges(text, pageCount);
  final stem = baseName(path).replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');
  final out = await uniquePath(parentOf(path), context.l10n.toolsPagesFileName(stem));
  if (!context.mounted) return;
  if (await _busy(context, context.l10n.toolsExtractingPages, () => extractPdfPages(path, pages, out)) &&
      context.mounted) {
    _done(context, out);
  }
}
