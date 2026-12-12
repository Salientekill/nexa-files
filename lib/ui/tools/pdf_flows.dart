import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../core/page_ranges.dart';
import '../../core/pdf_tools.dart';
import '../browser/browser_controller.dart';
import '../browser/entry_actions.dart' show runJobDialog;
import '../widgets/common.dart';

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
    if (context.mounted) showSnack(context, 'Não foi possível concluir: $e');
    return false;
  } finally {
    nav.pop();
  }
}

void _done(BuildContext context, String out) {
  BrowserController.instance.refresh();
  if (context.mounted) showSnack(context, 'PDF salvo em ${AppState.instance.friendlyPath(out)}');
}

/// Junta os PDFs selecionados (na ordem da lista) num novo arquivo na pasta [dir].
Future<void> mergePdfsFlow(BuildContext context, List<String> paths, String dir) async {
  final name = await promptText(
    context,
    'Juntar ${paths.length} PDFs',
    initial: 'PDFs juntos.pdf',
    ok: 'Juntar',
    validate: validateName,
  );
  if (name == null || !context.mounted) return;
  final out = await uniquePath(dir, name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf');
  if (!context.mounted) return;
  if (await _busy(context, 'Juntando PDFs…', () => mergePdfs(paths, out)) && context.mounted) _done(context, out);
}

/// Cria um PDF com uma página por imagem (ordem da lista), na pasta [dir].
Future<void> imagesToPdfFlow(BuildContext context, List<String> paths, String dir) async {
  final name = await promptText(
    context,
    'Criar PDF com ${plural(paths.length, 'imagem', 'imagens')}',
    initial: 'Documento.pdf',
    ok: 'Criar',
    validate: validateName,
  );
  if (name == null || !context.mounted) return;
  final out = await uniquePath(dir, name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf');
  if (!context.mounted) return;
  final job = prepareImagesJob(paths, (_) {});
  if (!await runJobDialog(context, 'Preparando imagens…', job) || !context.mounted) return;
  final images = await job.result;
  if (!context.mounted) return;
  if (await _busy(context, 'Criando PDF…', () => imagesToPdf(images, out)) && context.mounted) _done(context, out);
}

/// Pede um intervalo ("1-3, 5") e salva essas páginas num PDF novo ao lado do original.
Future<void> extractPagesFlow(BuildContext context, String path, int pageCount) async {
  final text = await promptText(
    context,
    'Extrair páginas ($pageCount no total)',
    label: 'Páginas, ex.: 1-3, 5, 8-',
    ok: 'Extrair',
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
  final out = await uniquePath(parentOf(path), '$stem (páginas).pdf');
  if (!context.mounted) return;
  if (await _busy(context, 'Extraindo páginas…', () => extractPdfPages(path, pages, out)) && context.mounted) {
    _done(context, out);
  }
}
