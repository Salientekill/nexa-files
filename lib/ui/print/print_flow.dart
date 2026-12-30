import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/media_tools.dart' show mediaWorkDir;
import '../../core/photo_android.dart' show printPdf, textToPdf;
import '../../core/text_encoding.dart';
import '../../l10n/l10n.dart';
import '../vault/vault_open.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import 'print_page.dart';

const printPhotoExts = {'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif', 'avif', 'bmp', 'gif'};
const _mostText = 2 * 1024 * 1024; // umas mil páginas

/// Se dá para imprimir [paths] juntos: só fotos, ou um PDF ou texto por vez. A impressão é a do Android.
bool printable(List<String> paths) =>
    Platform.isAndroid &&
    !paths.any(VaultOpen.contains) && // a cópia sairia do cofre
    paths.isNotEmpty &&
    (paths.every((p) => printPhotoExts.contains(extensionOf(p))) ||
        (paths.length == 1 && (extensionOf(paths.single) == 'pdf' || _isText(paths.single))));

bool _isText(String p) => FileKind.textExts.contains(extensionOf(p));

Future<void> printFlow(BuildContext context, List<String> paths) async {
  if (paths.every((p) => printPhotoExts.contains(extensionOf(p)))) return openPrintPhotos(context, paths);
  final path = paths.single, l = context.l10n;
  try {
    if (extensionOf(path) == 'pdf') return await printPdf(path, baseName(path), document: true);
    if (await File(path).length() > _mostText) {
      if (context.mounted) showSnack(context, l.printTextTooBig);
      return;
    }
    final text = await Isolate.run(() {
      final bytes = File(path).readAsBytesSync();
      return decodeText(bytes, detectEncoding(bytes).$1);
    });
    if (context.mounted) await printText(context, text, path);
  } on PlatformException catch (e) {
    if (context.mounted)
      showSnack(context, e.code == 'locked' ? l.printLocked : l.printFailed('${e.message ?? ''}'.trim()));
  } on FileSystemException catch (e) {
    if (context.mounted) showSnack(context, describeError(e));
  }
}

/// Imprime [text] como está agora, mesmo ainda não salvo em [path].
Future<void> printText(BuildContext context, String text, String path) async {
  final l = context.l10n;
  try {
    if (text.trim().isEmpty) {
      return showSnack(context, l.printEmpty);
    }
    final dir = await mediaWorkDir(); // a tela do Android ainda lê o arquivo depois: some no próximo uso
    final source = File(joinPath(dir.path, 'texto.txt'));
    await source.writeAsBytes(utf8.encode(text));
    final pdf = joinPath(dir.path, 'texto.pdf');
    // Código alinha pelas colunas; texto comum lê melhor na letra normal.
    await textToPdf(source.path, pdf, mono: !const {'txt', 'md', 'markdown', 'log'}.contains(extensionOf(path)));
    await printPdf(pdf, baseName(path), document: true);
  } on PlatformException catch (e) {
    if (context.mounted)
      showSnack(context, e.code == 'locked' ? l.printLocked : l.printFailed('${e.message ?? ''}'.trim()));
  } on FileSystemException catch (e) {
    if (context.mounted) showSnack(context, describeError(e));
  }
}
