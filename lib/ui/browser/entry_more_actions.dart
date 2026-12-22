import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/app_state.dart' show AppState;
import '../../core/apps.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../viewers/image_viewer.dart';
import '../viewers/media_player.dart';
import '../viewers/text_editor.dart';
import '../viewers/video_page.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import 'browser_controller.dart';
import 'entry_actions.dart';
import '../widgets/line_icon.dart';

// Ações do menu de arquivo trazidas do ES: Copiar/Mover para…, atalho na tela inicial,
// Abrir como e Pesquisar na web.

/// Escolhe a pasta de destino e copia ou move [paths] para lá. Devolve false se nada foi iniciado.
Future<bool> copyToFlow(
  BuildContext context,
  List<String> paths, {
  required bool move,
  VoidCallback? onFinished,
}) async {
  final start = paths.isEmpty ? null : parentOf(paths.first);
  final target = await pickFolder(
    context,
    title: move ? context.l10n.browserMoveToTitle : context.l10n.browserCopyToTitle,
    start: start,
    ok: move ? context.l10n.browserMoveHere : context.l10n.browserCopyHere,
  );
  if (target == null || !context.mounted) return false;
  if (paths.any((p) => isWithin(p, target))) {
    showSnack(context, context.l10n.browserPutIntoItself);
    return false;
  }
  if (move && paths.every((p) => parentOf(p) == target)) {
    showSnack(context, context.l10n.browserAlreadyHere);
    return false;
  }
  final started = await transferFlow(context, paths, target, move: move, onFinished: onFinished);
  if (!started) return false; // conflito cancelado
  BrowserController.instance.clearSelection();
  return true;
}

/// "Ocultar da lista" (ES Hide list): some do navegador sem renomear nem mover. Não é proteção: o cofre é.
void hideFromListFlow(BuildContext context, List<String> paths) {
  if (paths.isEmpty) return;
  final app = AppState.instance;
  app.hidePaths(paths);
  BrowserController.instance
    ..clearSelection()
    ..refresh();
  showSnack(
    context,
    app.settings.showHidden
        ? context.l10n.browserHiddenMarked(paths.length)
        : context.l10n.browserHiddenFromList(paths.length),
  );
}

Future<void> copyPathFlow(BuildContext context, String path) async {
  await Clipboard.setData(ClipboardData(text: path));
  if (context.mounted) showSnack(context, context.l10n.browserPathCopied);
}

/// "Extrair para…": escolhe a pasta e segue o mesmo fluxo de "Extrair aqui" (senha, teto de espaço livre).
Future<void> extractToFlow(BuildContext context, String archivePath) async {
  final target = await pickFolder(
    context,
    title: context.l10n.browserExtractTo,
    start: parentOf(archivePath),
    ok: context.l10n.browserExtractHere,
  );
  if (target == null || !context.mounted) return;
  await extractFlow(context, archivePath, destDir: target);
}

/// "Definir como…" (Android): papel de parede, foto do contato etc. pelo seletor do sistema.
Future<void> setAsFlow(BuildContext context, String path) async {
  try {
    await setImageAs(path);
  } on PlatformException catch (e) {
    // Fora do armazenamento principal (ex.: cartão SD) o FileProvider não gera o link.
    if (context.mounted) showSnack(context, context.l10n.browserSetAsFailed(e.message ?? ''));
  }
}

Future<void> pinShortcutFlow(BuildContext context, FsEntry e) async {
  if (!Platform.isAndroid) return;
  final ok = await pinShortcut(e.path, e.name);
  if (!ok && context.mounted) showSnack(context, context.l10n.browserNoShortcuts);
}

/// Abre ignorando a extensão (arquivo sem extensão ou com extensão errada).
Future<void> openAsFlow(BuildContext context, FsEntry e) async {
  final pick = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      Widget item(String id, IconData icon, String label) =>
          ListTile(leading: LineIcon(icon), title: Text(label), onTap: () => Navigator.pop(ctx, id));
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            item('text', Icons.description_rounded, ctx.l10n.browserOpenAsText),
            item('image', Icons.image_rounded, ctx.l10n.browserOpenAsImage),
            if (MediaPlayer.supported) ...[
              item('video', Icons.movie_rounded, ctx.l10n.browserOpenAsVideo),
              item('audio', Icons.music_note_rounded, ctx.l10n.browserOpenAsAudio),
            ],
            item('other', Icons.apps_rounded, ctx.l10n.browserOpenAsOtherApp),
          ],
        ),
      );
    },
  );
  if (pick == null || !context.mounted) return;
  if (pick == 'other') {
    await OpenFilex.open(e.path, type: '*/*');
    return;
  }
  final Widget page = switch (pick) {
    'text' => TextEditor(path: e.path),
    'image' => ImageViewer(paths: [e.path], initial: e.path),
    'video' => VideoPage(path: e.path),
    _ => MediaPlayer(path: e.path),
  };
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
}

Future<void> webSearch(FsEntry e) => openUrl(Uri.https('www.google.com', '/search', {'q': e.name}).toString());

/// Linha extra para APKs na lista e no menu: "WhatsApp 2.24 · Instalado (2.23)".
/// [fallback] aparece enquanto carrega e se o arquivo não for um APK válido.
Widget apkSubtitle(String path, TextStyle? style, {String fallback = ''}) => FutureBuilder<ApkInfo?>(
  future: apkInfo(path),
  builder: (context, snap) {
    final a = snap.data;
    if (a == null) return fallback.isEmpty ? const SizedBox.shrink() : Text(fallback, style: style);
    final state = a.installed == null
        ? context.l10n.browserApkNotInstalled
        : a.installed == a.version
        ? context.l10n.browserApkInstalled
        : context.l10n.browserApkInstalledVersion('${a.installed}');
    return Text('${a.label} ${a.version} · $state', maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
  },
);
