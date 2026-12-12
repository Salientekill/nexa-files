import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/app_state.dart' show AppState;
import '../../core/apps.dart';
import '../../core/fs.dart';
import '../viewers/image_viewer.dart';
import '../viewers/media_player.dart';
import '../viewers/text_editor.dart';
import '../viewers/video_page.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import 'browser_controller.dart';
import 'entry_actions.dart';

// Ações do menu de arquivo trazidas do ES: Copiar/Mover para…, atalho na tela inicial,
// Abrir como e Pesquisar na web.

/// Escolhe a pasta de destino e copia ou move [paths] para lá.
Future<void> copyToFlow(BuildContext context, List<String> paths, {required bool move}) async {
  final start = paths.isEmpty ? null : parentOf(paths.first);
  final target = await pickFolder(
    context,
    title: move ? 'Mover para' : 'Copiar para',
    start: start,
    ok: move ? 'Mover aqui' : 'Copiar aqui',
  );
  if (target == null || !context.mounted) return;
  if (paths.any((p) => isWithin(p, target))) {
    return showSnack(context, 'Não dá para colocar uma pasta dentro dela mesma');
  }
  if (move && paths.every((p) => parentOf(p) == target)) return showSnack(context, 'Já está nesta pasta');
  await transferFlow(context, paths, target, move: move);
  BrowserController.instance.clearSelection();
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
        ? '${plural(paths.length, 'item marcado', 'itens marcados')} — some quando "Mostrar ocultos" estiver desligado'
        : '${plural(paths.length, 'item oculto', 'itens ocultos')} da lista • Configurações › Itens ocultos',
  );
}

Future<void> copyPathFlow(BuildContext context, String path) async {
  await Clipboard.setData(ClipboardData(text: path));
  if (context.mounted) showSnack(context, 'Caminho copiado');
}

/// "Extrair para…": escolhe a pasta e segue o mesmo fluxo de "Extrair aqui" (senha, teto de espaço livre).
Future<void> extractToFlow(BuildContext context, String archivePath) async {
  final target = await pickFolder(context, title: 'Extrair para', start: parentOf(archivePath), ok: 'Extrair aqui');
  if (target == null || !context.mounted) return;
  await extractFlow(context, archivePath, destDir: target);
}

/// "Definir como…" (Android): papel de parede, foto do contato etc. pelo seletor do sistema.
Future<void> setAsFlow(BuildContext context, String path) async {
  try {
    await setImageAs(path);
  } on PlatformException catch (e) {
    // Fora do armazenamento principal (ex.: cartão SD) o FileProvider não gera o link.
    if (context.mounted) showSnack(context, 'Não foi possível abrir o "Usar como": ${e.message}');
  }
}

Future<void> pinShortcutFlow(BuildContext context, FsEntry e) async {
  if (!Platform.isAndroid) return;
  final ok = await pinShortcut(e.path, e.name);
  if (!ok && context.mounted) showSnack(context, 'O launcher deste aparelho não aceita atalhos');
}

/// Abre ignorando a extensão (arquivo sem extensão ou com extensão errada).
Future<void> openAsFlow(BuildContext context, FsEntry e) async {
  final pick = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      Widget item(String id, IconData icon, String label) =>
          ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(ctx, id));
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            item('text', Icons.description_rounded, 'Texto'),
            item('image', Icons.image_rounded, 'Imagem'),
            if (MediaPlayer.supported) ...[
              item('video', Icons.movie_rounded, 'Vídeo'),
              item('audio', Icons.music_note_rounded, 'Áudio'),
            ],
            item('other', Icons.apps_rounded, 'Outro app…'),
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

/// Linha extra para APKs na lista e no menu: "WhatsApp 2.24 • Instalado (2.23)".
/// [fallback] aparece enquanto carrega e se o arquivo não for um APK válido.
Widget apkSubtitle(String path, TextStyle? style, {String fallback = ''}) => FutureBuilder<ApkInfo?>(
  future: apkInfo(path),
  builder: (_, snap) {
    final a = snap.data;
    if (a == null) return fallback.isEmpty ? const SizedBox.shrink() : Text(fallback, style: style);
    final state = a.installed == null
        ? 'Não instalado'
        : a.installed == a.version
        ? 'Instalado'
        : 'Instalado (${a.installed})';
    return Text('${a.label} ${a.version} • $state', maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
  },
);
