import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/scan/scan_session.dart';
import '../../l10n/l10n.dart';
import '../home/hub_tools.dart' show primaryRoot;
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/file_picker_page.dart';
import 'scan_camera_page.dart';
import 'scan_pages_page.dart';

/// Há um documento sendo escaneado: abrir outro por cima jogaria fora as páginas dele.
bool get scanOpen => _open > 0;
int _open = 0;

/// Escanear documento: câmera no Android; no computador, fotos que já existem. Salva em [dir] (padrão: Documentos).
Future<void> scanFlow(BuildContext context, {String? dir}) async {
  final target = dir ?? joinPath(primaryRoot(), Platform.isAndroid ? 'Documents' : '');
  final nav = Navigator.of(context);
  _open++;
  ScanSession? opened;
  try {
    final session = opened = await ScanSession.open();
    if (!context.mounted) return;
    if (Platform.isAndroid) {
      await nav.push(
        MaterialPageRoute<void>(
          builder: (_) => ScanCameraPage(session: session, dir: target),
        ),
      );
    } else if (await addScanPhotos(context, session)) {
      await nav.push(
        MaterialPageRoute<void>(
          builder: (_) => ScanPagesPage(session: session, dir: target),
        ),
      );
    }
  } finally {
    opened?.close();
    _open--;
  }
}

/// Escolhe fotos prontas e acrescenta uma página para cada. Diz se entrou alguma.
Future<bool> addScanPhotos(BuildContext context, ScanSession session) async {
  final l = context.l10n;
  final picked = await pickFiles(context, FileKind.image, multiple: true, title: l.scanPickPhotos);
  if (picked == null || picked.isEmpty || !context.mounted) return false;
  final nav = Navigator.of(context), messenger = context;
  final done = ValueNotifier(0);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(l.toolsPreparingImages),
        content: ValueListenableBuilder(
          valueListenable: done,
          builder: (_, n, _) => LinearProgressIndicator(value: n / picked.length),
        ),
      ),
    ),
  );
  var added = 0;
  Object? error;
  for (final path in picked) {
    try {
      await session.add(path);
      added++;
    } on Object catch (e) {
      error = e;
    }
    done.value++;
  }
  nav.pop();
  done.dispose();
  if (error != null && messenger.mounted) showSnack(messenger, l.scanPhotoFailed(describeError(error)));
  return added > 0;
}

/// Nome sugerido: "Documento 2026-12-22 15h40".
String scanFileName(AppLocalizations l) {
  final now = DateTime.now();
  String two(int v) => '$v'.padLeft(2, '0');
  return l.scanFileName('${now.year}-${two(now.month)}-${two(now.day)} ${two(now.hour)}h${two(now.minute)}');
}

/// Sair com páginas por salvar pede confirmação.
Future<bool> confirmDiscardScan(BuildContext context, ScanSession session) async =>
    session.pages.isEmpty ||
    await confirm(
      context,
      context.l10n.scanDiscardTitle,
      context.l10n.scanDiscardMessage(session.pages.length),
      ok: context.l10n.scanDiscard,
      destructive: true,
    );

String friendlyScanDir(String dir) => AppState.instance.friendlyPath(dir);
