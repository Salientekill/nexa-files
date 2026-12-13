import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/storage_index_service.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/archive_multi.dart' show PackFormat, PackLevel;
import '../../core/archive_ops.dart';
import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../../core/jobs.dart';
import '../../core/notifications.dart';
import '../../core/platform_bridge.dart';
import '../../core/transfer.dart';
import '../editors/docx_editor_page.dart';
import '../editors/image_editor_page.dart';
import '../editors/video_editor_page.dart';
import '../viewers/image_viewer.dart';
import '../viewers/media_player.dart';
import '../viewers/music_actions.dart';
import '../viewers/pdf_viewer_page.dart';
import '../viewers/text_editor.dart';
import '../viewers/video_page.dart';
import '../viewers/zip_viewer.dart';
import '../widgets/common.dart';
import '../network/cast_page.dart';
import '../network/nearby_page.dart';
import '../shell.dart';
import 'browser_controller.dart';
import 'details_sheet.dart';
import 'entry_more_actions.dart';

/// Abre no visualizador embutido quando existe; senão, no app padrão do sistema.
Future<void> openEntry(BuildContext context, FsEntry e, {List<FsEntry> siblings = const []}) async {
  final ext = e.ext;
  Widget? page;
  if (e.kind == FileKind.image && ext != 'psd' && ext != 'raw') {
    final images = siblings.where((s) => !s.isDir && s.kind == FileKind.image).map((s) => s.path).toList();
    page = ImageViewer(paths: images.isEmpty ? [e.path] : images, initial: e.path);
  } else if (FileKind.textExts.contains(ext) || (ext.isEmpty && e.size < 512 * 1024)) {
    page = TextEditor(path: e.path);
  } else if (ext == 'docx') {
    page = DocxEditorPage(path: e.path);
  } else if (ext == 'pdf') {
    page = PdfViewerPage(path: e.path);
  } else if (isArchivePath(e.path)) {
    page = ZipViewer(path: e.path);
  } else if (e.kind == FileKind.video && MediaPlayer.supported) {
    page = VideoPage(path: e.path);
  } else if (e.kind == FileKind.audio && MediaPlayer.supported) {
    page = MediaPlayer(path: e.path);
  }
  if (page != null) {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page!));
    return;
  }
  await openExternally(context, e.path);
}

Future<void> openExternally(BuildContext context, String path) async {
  final r = await OpenFilex.open(path);
  if (r.type != ResultType.done && context.mounted) {
    showSnack(context, r.type == ResultType.noAppToOpen ? 'Nenhum app instalado abre este tipo de arquivo' : r.message);
  }
}

/// Acima disso o Compartilhar do sistema fica lento ou falha (limite do Binder); melhor compactar.
const shareFileLimit = 100;

/// Compartilhar pelo sistema. Pastas entram com os arquivos de dentro (até [shareFileLimit]).
Future<void> shareEntries(List<FsEntry> entries, {BuildContext? context}) async {
  void warn(String text) => context != null && context.mounted ? showSnack(context, text) : null;
  final List<String> files;
  try {
    files = await _filesForShare(entries);
  } on FileSystemException catch (e) {
    return warn('Não foi possível ler a pasta: ${e.message}');
  }
  if (files.isEmpty) return warn('Nada para compartilhar: a pasta está vazia');
  if (files.length > shareFileLimit) {
    return warn(
      'Mais de $shareFileLimit arquivos é demais para compartilhar de uma vez. '
      'Compacte a pasta ou use "Enviar para aparelho".',
    );
  }
  await SharePlus.instance.share(ShareParams(files: [for (final f in files) XFile(f)]));
}

/// Arquivos a compartilhar; para de varrer ao passar do limite (pastas com milhares de arquivos).
Future<List<String>> _filesForShare(List<FsEntry> entries) async {
  final out = <String>[];
  for (final e in entries) {
    if (!e.isDir) {
      out.add(e.path);
    } else {
      await for (final f in Directory(e.path).list(recursive: true, followLinks: false)) {
        if (f is File) out.add(f.path);
        if (out.length > shareFileLimit) return out;
      }
    }
    if (out.length > shareFileLimit) return out;
  }
  return out;
}

Future<void> renameFlow(BuildContext context, FsEntry e) async {
  final name = await promptText(context, 'Renomear', initial: e.name, validate: validateName, ok: 'Renomear');
  if (name == null || name == e.name) return;
  try {
    final newPath = await renameEntry(e.path, name);
    await scanMedia([e.path, newPath]);
    BrowserController.instance.refresh();
  } on FileSystemException catch (err) {
    if (context.mounted) showSnack(context, err.message);
  }
}

Future<void> newFolderFlow(BuildContext context, String dir) async {
  final name = await promptText(context, 'Nova pasta', validate: validateName, ok: 'Criar');
  if (name == null) return;
  try {
    await createFolder(dir, name);
    BrowserController.instance.refresh();
  } on FileSystemException catch (err) {
    if (context.mounted) showSnack(context, err.message);
  }
}

Future<void> newFileFlow(BuildContext context, String dir) async {
  final name = await promptText(
    context,
    'Novo arquivo de texto',
    initial: 'nota.txt',
    validate: validateName,
    ok: 'Criar',
  );
  if (name == null) return;
  try {
    final path = await createTextFile(dir, name);
    BrowserController.instance.refresh();
    if (context.mounted) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TextEditor(path: path)));
    }
  } on FileSystemException catch (err) {
    if (context.mounted) showSnack(context, err.message);
  }
}

/// Exclui (para a lixeira por padrão). Retorna true se algo foi removido.
Future<bool> deleteFlow(BuildContext context, List<String> paths) async {
  if (paths.isEmpty) return false;
  final app = AppState.instance;
  final toTrash = app.settings.useTrash;
  final what = paths.length == 1 ? '"${baseName(paths.first)}"' : '${formatCount(paths.length)} itens';
  final ok = await confirm(
    context,
    toTrash ? 'Mover para a lixeira?' : 'Excluir permanentemente?',
    toTrash ? '$what poderá ser restaurado pela Lixeira.' : '$what será apagado para sempre.',
    ok: toTrash ? 'Mover' : 'Excluir',
    destructive: !toTrash,
  );
  if (!ok) return false;
  var failed = 0;
  for (final p in paths) {
    try {
      toTrash ? await app.trash.moveToTrash(p) : await deletePermanently(p);
    } on FileSystemException {
      failed++;
    }
  }
  if (!toTrash) await scanMedia(paths);
  StorageIndexService.instance.markDirty(paths);
  BrowserController.instance
    ..clearSelection()
    ..refresh();
  if (context.mounted) {
    final done = paths.length - failed;
    showSnack(
      context,
      failed == 0
          ? (toTrash
                ? '${plural(done, 'item movido', 'itens movidos')} para a lixeira'
                : plural(done, 'item excluído', 'itens excluídos'))
          : 'Concluído com ${plural(failed, 'falha', 'falhas')} — verifique as permissões',
    );
  }
  return failed < paths.length;
}

Future<void> pasteFlow(BuildContext context, String targetDir) async {
  final clip = AppState.instance.clipboard;
  if (clip == null) return;
  if (await transferFlow(context, clip.paths, targetDir, move: clip.cut)) AppState.instance.clearClipboard();
}

/// O que fazer com [conflicts] nomes repetidos no destino; null = cancelou.
Future<ConflictPolicy?> askConflictPolicy(BuildContext context, int conflicts) => showModalBottomSheet<ConflictPolicy>(
  context: context,
  builder: (ctx) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: Text(
            '${plural(conflicts, 'item já existe', 'itens já existem')} aqui',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.library_add_rounded),
          title: const Text('Manter os dois'),
          subtitle: const Text('Os novos recebem " (1)" no nome'),
          onTap: () => Navigator.pop(ctx, ConflictPolicy.keepBoth),
        ),
        ListTile(
          leading: const Icon(Icons.swap_horiz_rounded),
          title: const Text('Substituir'),
          onTap: () => Navigator.pop(ctx, ConflictPolicy.overwrite),
        ),
        ListTile(
          leading: const Icon(Icons.skip_next_rounded),
          title: const Text('Pular os repetidos'),
          onTap: () => Navigator.pop(ctx, ConflictPolicy.skip),
        ),
      ],
    ),
  ),
);

/// Copia/move [paths] para [targetDir], perguntando o que fazer com nomes repetidos. false = cancelou.
/// [onFinished]: chamado quando a transferência termina (concluída, falha ou cancelada).
Future<bool> transferFlow(
  BuildContext context,
  List<String> paths,
  String targetDir, {
  required bool move,
  VoidCallback? onFinished,
}) async {
  final app = AppState.instance;
  final names = paths.map(baseName).toSet();
  final existing = await listDirectory(targetDir, showHidden: true);
  final conflicts = existing.where((e) => names.contains(e.name)).length;
  var policy = ConflictPolicy.keepBoth;
  if (conflicts > 0 && context.mounted) {
    final chosen = await askConflictPolicy(context, conflicts);
    if (chosen == null) return false;
    policy = chosen;
  }
  final task = app.startTransfer(paths, targetDir, move: move, policy: policy);
  if (onFinished != null) {
    void check() {
      if (!task.finished) return;
      task.removeListener(check);
      onFinished();
    }

    task.addListener(check);
  }
  return true;
}

Future<void> compressFlow(BuildContext context, List<FsEntry> entries, String dir) async {
  if (entries.isEmpty) return;
  final suggested = entries.length == 1 ? entries.first.name : 'Arquivos';
  final options = await _packOptions(context, suggested);
  if (options == null || !context.mounted) return;
  final (name, password, format, level) = options;
  final suffix = '.${format.ext}';
  final outPath = await uniquePath(dir, name.toLowerCase().endsWith(suffix) ? name : '$name$suffix');
  final sources = [for (final e in entries) e.path];
  if (!context.mounted) return;
  final ok = await runJobDialog(
    context,
    'Compactando…',
    packJob(sources, outPath, format, password: password, level: level),
  );
  if (!ok) await deletePermanently(outPath); // cancelado/falhou: não deixa um arquivo corrompido
  StorageIndexService.instance.markDirty([outPath]);
  BrowserController.instance.refresh();
  if (ok && password != null && context.mounted) {
    showSnack(context, '${format.label} protegido com senha (AES-256) criado');
  }
}

/// Nome, formato, compressão (só ZIP) e senha opcional (digitada duas vezes para evitar erro de digitação).
Future<(String, String?, PackFormat, PackLevel)?> _packOptions(BuildContext context, String suggested) {
  final name = TextEditingController(text: suggested);
  final pass = TextEditingController(), again = TextEditingController();
  var protect = false;
  var format = AppState.instance.settings.packFormat;
  var level = AppState.instance.settings.packLevel;
  String? error;
  return showDialog<(String, String?, PackFormat, PackLevel)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void submit() {
          final err =
              validateName(name.text) ??
              (protect && pass.text.length < 4 ? 'A senha precisa de pelo menos 4 caracteres' : null) ??
              (protect && pass.text != again.text ? 'As senhas não conferem' : null);
          if (err != null) return setState(() => error = err);
          Navigator.pop(ctx, (name.text.trim(), protect && format.supportsPassword ? pass.text : null, format, level));
        }

        return AlertDialog(
          title: const Text('Compactar'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Nome'),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<PackFormat>(
                    segments: [for (final f in PackFormat.values) ButtonSegment(value: f, label: Text(f.label))],
                    selected: {format},
                    onSelectionChanged: (v) => setState(() => format = v.first),
                  ),
                ),
                const SizedBox(height: 6),
                Text(switch (format) {
                  PackFormat.zip => 'Abre em qualquer aparelho, sem app extra.',
                  PackFormat.sevenZ => 'Arquivos menores (LZMA2). Precisa de 7-Zip ou similar para abrir.',
                  PackFormat.tar => 'Junta sem comprimir; comum em Linux e backups.',
                }, style: Theme.of(ctx).textTheme.bodySmall),
                if (format == PackFormat.zip) ...[
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Compressão', style: Theme.of(ctx).textTheme.titleSmall),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<PackLevel>(
                      segments: [for (final l in PackLevel.values) ButtonSegment(value: l, label: Text(l.label))],
                      selected: {level},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => setState(() => level = v.first),
                    ),
                  ),
                ],
                if (format.supportsPassword)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Proteger com senha'),
                    subtitle: const Text('Criptografia AES-256'),
                    value: protect,
                    onChanged: (v) => setState(() => protect = v),
                  ),
                if (protect && format.supportsPassword) ...[
                  TextField(
                    controller: pass,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Senha'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: again,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Repita a senha'),
                    onSubmitted: (_) => submit(),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: submit, child: const Text('Compactar')),
          ],
        );
      },
    ),
  );
}

/// Extrai numa pasta nova ao lado do compactado (ou em [destDir]). Pede a senha se for protegido.
Future<void> extractFlow(BuildContext context, String zipPath, {String? destDir}) async {
  final dir = destDir ?? parentOf(zipPath);
  final stem = archiveStem(baseName(zipPath));
  final dest = await uniquePath(dir, stem);
  String? password;
  while (true) {
    if (!context.mounted) return;
    Object? failure;
    final ok = await runJobDialog(
      context,
      'Extraindo…',
      // Teto = espaço livre do destino: um arquivo-bomba para ao encher o disco, não depois.
      unzipJob(zipPath, dest, password: password, maxBytes: AppState.instance.volumeOf(dest)?.free),
      onError: (e) => failure = e,
    );
    if (ok) {
      StorageIndexService.instance.markDirty([dest]);
      BrowserController.instance.refresh();
      if (context.mounted) showSnack(context, 'Extraído em ${AppState.instance.friendlyPath(dest)}');
      return;
    }
    // Cancelar mata o isolate no meio: a pasta nova (nome único, só desta extração) sai junto.
    await deletePermanently(dest).catchError((_) {});
    if (failure == null || !isPasswordError(failure!) || !context.mounted) {
      if (failure != null && context.mounted) showSnack(context, 'Não foi possível extrair: $failure');
      return;
    }
    password = await promptText(
      context,
      password == null ? 'Arquivo protegido por senha' : 'Senha incorreta',
      label: 'Senha',
      ok: 'Extrair',
      obscure: true,
    );
    if (password == null) return;
  }
}

/// Diálogo modal com progresso e botão Cancelar para um [Job]. Retorna true se concluiu.
Future<bool> runJobDialog<T>(BuildContext context, String title, Job<T> job, {void Function(Object)? onError}) async {
  var ok = false;
  final nav = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    // PopScope: o "voltar" do Android não fecha o diálogo (o pop final fecharia a tela errada).
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(title),
        content: const LinearProgressIndicator(),
        actions: [TextButton(onPressed: job.cancel, child: const Text('Cancelar'))],
      ),
    ),
  );
  final notice = TaskNotice(title, onCancel: job.cancel)..progress('Em andamento…');
  try {
    await job.result;
    ok = true;
    notice.finish(ok: true);
  } on JobCancelled {
    ok = false;
    notice.finish(ok: null);
  } catch (e) {
    notice.finish(ok: false, text: '$e');
    if (onError != null) {
      onError(e);
    } else if (context.mounted) {
      showSnack(context, 'Erro: $e');
    }
  } finally {
    nav.pop();
  }
  return ok;
}

/// Menu de um item (toque longo no celular / botão direito no PC).
Future<void> showEntryMenu(BuildContext context, FsEntry e) async {
  final app = AppState.instance;
  final ctrl = BrowserController.instance;
  void close() => Navigator.pop(context);
  await showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: FileIcon(path: e.path, isDir: e.isDir, size: 40),
              title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: e.ext == 'apk'
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(entrySubtitle(e)), apkSubtitle(e.path, null)],
                    )
                  : Text(entrySubtitle(e)),
            ),
            const Divider(),
            if (e.isDir)
              ListTile(
                leading: const Icon(Icons.tab_rounded),
                title: const Text('Abrir em nova aba'),
                onTap: () {
                  close();
                  ctrl.open(e.path, newTab: true);
                },
              ),
            if (!e.isDir)
              ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: const Text('Abrir com…'),
                onTap: () {
                  close();
                  openExternally(context, e.path);
                },
              ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copiar'),
              onTap: () {
                close();
                app.setClipboard([e.path], cut: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.content_cut_rounded),
              title: const Text('Recortar'),
              onTap: () {
                close();
                app.setClipboard([e.path], cut: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_rename_outline_rounded),
              title: const Text('Renomear'),
              onTap: () {
                close();
                renameFlow(context, e);
              },
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_move_rounded),
              title: const Text('Mover para…'),
              onTap: () {
                close();
                copyToFlow(context, [e.path], move: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.file_copy_rounded),
              title: const Text('Copiar para…'),
              onTap: () {
                close();
                copyToFlow(context, [e.path], move: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.link_rounded),
              title: const Text('Copiar caminho'),
              onTap: () {
                close();
                copyPathFlow(context, e.path);
              },
            ),
            if (!e.isDir)
              ListTile(
                leading: const Icon(Icons.open_in_browser_rounded),
                title: const Text('Abrir como…'),
                onTap: () {
                  close();
                  openAsFlow(context, e);
                },
              ),
            if (!e.isDir && FileKind.of(e.path) == FileKind.audio) ...[
              ListTile(
                leading: const Icon(Icons.playlist_add_rounded),
                title: const Text('Adicionar à playlist'),
                onTap: () {
                  close();
                  addToPlaylist(context, [e.path]);
                },
              ),
              if (Platform.isAndroid)
                ListTile(
                  leading: const Icon(Icons.ring_volume_rounded),
                  title: const Text('Definir como toque'),
                  onTap: () {
                    close();
                    setAsRingtone(context, e.path);
                  },
                ),
            ],
            if (Platform.isAndroid)
              ListTile(
                leading: const Icon(Icons.add_to_home_screen_rounded),
                title: const Text('Adicionar à tela inicial'),
                onTap: () {
                  close();
                  pinShortcutFlow(context, e);
                },
              ),
            ListTile(
              leading: const Icon(Icons.travel_explore_rounded),
              title: const Text('Pesquisar na web'),
              onTap: () {
                close();
                webSearch(e);
              },
            ),
            if (e.kind == FileKind.image && editableImageExts.contains(e.ext))
              ListTile(
                leading: const Icon(Icons.auto_fix_high_rounded),
                title: const Text('Editar imagem'),
                onTap: () {
                  close();
                  editImageFlow(context, e.path);
                },
              ),
            if (e.kind == FileKind.image && !e.isDir && Platform.isAndroid)
              ListTile(
                leading: const Icon(Icons.wallpaper_rounded),
                title: const Text('Definir como…'),
                subtitle: const Text('Papel de parede, foto do contato'),
                onTap: () {
                  close();
                  setAsFlow(context, e.path);
                },
              ),
            if (e.kind == FileKind.video && Platform.isAndroid)
              ListTile(
                leading: const Icon(Icons.movie_edit),
                title: const Text('Editar vídeo'),
                onTap: () {
                  close();
                  editVideoFlow(context, e.path);
                },
              ),
            if (!e.isDir && const {FileKind.video, FileKind.audio, FileKind.image}.contains(e.kind))
              ListTile(
                leading: const Icon(Icons.cast_rounded),
                title: const Text('Transmitir para TV'),
                onTap: () {
                  close();
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CastPage(path: e.path)));
                },
              ),
            ListTile(
              leading: const Icon(Icons.share_rounded),
              title: const Text('Compartilhar'),
              onTap: () {
                close();
                shareEntries([e], context: context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.send_to_mobile_rounded),
              title: const Text('Enviar para aparelho'),
              onTap: () {
                close();
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NearbyPage(paths: [e.path])));
              },
            ),
            if (e.ext == 'apk')
              ListTile(
                leading: const Icon(Icons.folder_zip_outlined),
                title: const Text('Ver conteúdo'),
                onTap: () {
                  close();
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ZipViewer(path: e.path)));
                },
              ),
            if (isArchivePath(e.path)) ...[
              ListTile(
                leading: const Icon(Icons.unarchive_rounded),
                title: const Text('Extrair aqui'),
                onTap: () {
                  close();
                  extractFlow(context, e.path);
                },
              ),
              ListTile(
                leading: const Icon(Icons.drive_folder_upload_rounded),
                title: const Text('Extrair para…'),
                onTap: () {
                  close();
                  extractToFlow(context, e.path);
                },
              ),
            ] else
              ListTile(
                leading: const Icon(Icons.folder_zip_rounded),
                title: const Text('Compactar (ZIP/7z)'),
                onTap: () {
                  close();
                  compressFlow(context, [e], parentOf(e.path));
                },
              ),
            ListTile(
              leading: Icon(app.isBookmarked(e.path) ? Icons.star_rounded : Icons.star_outline_rounded),
              title: Text(app.isBookmarked(e.path) ? 'Remover dos favoritos' : 'Adicionar aos favoritos'),
              onTap: () {
                close();
                app.toggleBookmark(e.path);
              },
            ),
            ListTile(
              leading: Icon(app.isPinned(e.path) ? Icons.push_pin_rounded : Icons.push_pin_outlined),
              title: Text(app.isPinned(e.path) ? 'Desafixar do topo' : 'Fixar no topo'),
              onTap: () {
                close();
                app.togglePinned(e.path);
                BrowserController.instance.refresh();
              },
            ),
            ListTile(
              leading: const Icon(Icons.visibility_off_rounded),
              title: const Text('Ocultar da lista'),
              onTap: () {
                close();
                hideFromListFlow(context, [e.path]);
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('Detalhes'),
              onTap: () {
                close();
                showDetails(context, e);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: Theme.of(ctx).colorScheme.error),
              title: Text('Excluir', style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
              onTap: () {
                close();
                deleteFlow(context, [e.path]);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Abre um favorito: pasta no navegador, arquivo no visualizador certo.
Future<void> openBookmark(BuildContext context, String path) async {
  final e = await statEntry(path);
  if (!context.mounted) return;
  if (e == null) return showSnack(context, 'Não encontrado: ${AppState.instance.friendlyPath(path)}');
  e.isDir ? Nav.instance.openFolder(path) : await openEntry(context, e);
}
