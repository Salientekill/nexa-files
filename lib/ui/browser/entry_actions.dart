import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/shrink.dart' show shrinkableExts;
import '../../core/storage_index_service.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/archive_multi.dart' show PackFormat, PackLevel;
import '../../core/archive_ops.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/heic.dart';
import '../../core/saf.dart';
import '../../core/tags.dart';
import '../../core/vault.dart';
import '../home/hub_tools.dart';
import '../../l10n/l10n.dart';
import '../../core/job_builders.dart';
import '../../core/jobs.dart';
import '../../core/notifications.dart';
import '../../core/platform_bridge.dart';
import '../../core/transfer.dart';
import '../../core/trash.dart' show TrashItem;
import '../editors/docx_editor_page.dart';
import '../editors/image_editor_page.dart';
import '../editors/photo_ai_page.dart';
import '../editors/video_editor_page.dart';
import '../media/media_menu.dart';
import '../photos/collage_page.dart' show collageExts;
import '../photos/heic_page.dart';
import '../photos/hide_faces_page.dart';
import '../photos/qr_page.dart';
import '../viewers/image_viewer.dart';
import '../viewers/media_player.dart';
import '../viewers/music_actions.dart';
import '../photo_location_ui.dart' show withoutLocation;
import '../shrink/shrink_pdf_page.dart';
import '../shrink/shrink_photos_page.dart';
import '../viewers/pdf_viewer_page.dart';
import '../viewers/text_editor.dart';
import '../viewers/video_page.dart';
import '../viewers/document_viewer_page.dart';
import '../viewers/zip_viewer.dart';
import '../print/print_flow.dart';
import '../trash_actions.dart';
import '../viewers/now_playing.dart' show appNavigator;
import '../widgets/common.dart';
import '../speech/speech_page.dart';
import '../widgets/line_icon.dart';
import '../widgets/run_each.dart';
import '../network/cast_page.dart';
import '../network/nearby_page.dart';
import '../tools/folder_compare_page.dart';
import '../shell.dart';
import '../tags/tag_widgets.dart';
import 'browser_controller.dart';
import 'details_sheet.dart';
import 'entry_more_actions.dart';
import '../widgets/error_text.dart';

/// Playlist HLS (.m3u8) só com pedaços locais. Lista de canais/IPTV ou com links da internet abre fora.
bool isLocalHls(String path) {
  try {
    final f = File(path).openSync();
    try {
      final text = String.fromCharCodes(f.readSync(64 * 1024));
      return text.startsWith('#EXTM3U') && text.contains('#EXT-X-') && !text.contains('://');
    } finally {
      f.closeSync();
    }
  } on FileSystemException {
    return false;
  }
}

/// Abre no visualizador embutido quando existe; senão, no app padrão do sistema.
/// true se abriu numa tela do app (e esperou ela fechar).
Future<bool> openEntry(BuildContext context, FsEntry e, {List<FsEntry> siblings = const []}) async {
  // Só com permissão: sem ela a pasta do próprio Nexa em Android/data abre pelo caminho comum.
  if (await safDoc(e.path) != null) return context.mounted && await _openSafCopy(context, e);
  if (!context.mounted) return false;
  final ext = e.ext;
  final mpegTs = ext == 'ts' && FileKind.ofFile(e.path) == FileKind.video;
  Widget? page;
  if (viewableDocuments.contains(ext)) {
    page = DocumentViewerPage(path: e.path);
  } else if (e.kind == FileKind.image) {
    final images = siblings
        .where((s) => !s.isDir && s.kind == FileKind.image && !previewPhotos.contains(s.ext))
        .map((s) => s.path)
        .toList();
    page = ImageViewer(paths: images.isEmpty ? [e.path] : images, initial: e.path);
  } else if ((FileKind.textExts.contains(ext) && !mpegTs) || (ext.isEmpty && e.size < 512 * 1024)) {
    page = TextEditor(path: e.path);
  } else if (ext == 'docx') {
    page = DocxEditorPage(path: e.path);
  } else if (ext == 'pdf') {
    page = PdfViewerPage(path: e.path);
  } else if (isArchivePath(e.path)) {
    page = ZipViewer(path: e.path);
  } else if ((e.kind == FileKind.video || mpegTs || (ext == 'm3u8' && isLocalHls(e.path))) && MediaPlayer.supported) {
    page = VideoPage(path: e.path);
  } else if (e.kind == FileKind.audio && MediaPlayer.supported) {
    page = MediaPlayer(path: e.path);
  }
  if (page != null) {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page!));
    return true;
  }
  await openExternally(context, e.path);
  return false;
}

/// Android/data|obb pelo SAF: visualizadores e apps precisam de um caminho comum, então abre uma cópia. Se ela foi
/// alterada numa tela do app (editor de texto, docx…), grava de volta ao fechar; antes o "Salvar" ia para a cópia e
/// o arquivo de verdade ficava igual. Num app externo a cópia fica (ele pode ainda estar lendo) e não volta.
Future<bool> _openSafCopy(BuildContext context, FsEntry e) async {
  final String? temp;
  try {
    temp = await safTempCopy(e.path);
  } on FileSystemException catch (err) {
    if (context.mounted) showSnack(context, err.message);
    return false;
  }
  final copy = temp == null ? null : await statEntry(temp);
  if (copy == null || !context.mounted) return false;
  final inApp = await openEntry(context, copy);
  if (!inApp) return false;
  try {
    final after = await File(copy.path).stat();
    if (after.modified != copy.modified || after.size != copy.size) await safReplaceFile(copy.path, e.path);
    await Directory(parentOf(copy.path)).delete(recursive: true);
  } on FileSystemException catch (err) {
    if (context.mounted) showSnack(context, err.message);
  }
  return true;
}

Future<void> openExternally(BuildContext context, String path) async {
  final r = await OpenFilex.open(path);
  if (r.type != ResultType.done && context.mounted) {
    showSnack(context, r.type == ResultType.noAppToOpen ? context.l10n.browserNoAppToOpen : r.message);
  }
}

/// Acima disso o Compartilhar do sistema fica lento ou falha (limite do Binder); melhor compactar.
const shareFileLimit = 100;

/// Compartilhar pelo sistema. Pastas entram com os arquivos de dentro (até [shareFileLimit]).
Future<void> shareEntries(List<FsEntry> entries, {BuildContext? context}) async {
  void warn(String Function(AppLocalizations) text) =>
      context != null && context.mounted ? showSnack(context, text(context.l10n)) : null;
  List<String> files;
  try {
    files = await _filesForShare(entries);
  } on FileSystemException catch (e) {
    return warn((l) => l.browserCannotReadFolder(e.message));
  }
  if (files.isEmpty) return warn((l) => l.browserNothingToShare);
  if (files.length > shareFileLimit) {
    return warn((l) => l.browserTooManyToShare(shareFileLimit));
  }
  if (context != null && context.mounted) {
    final ready = await withoutLocation(context, files);
    if (ready == null) return;
    files = ready;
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

Future<String> _rename(String path, String name) async {
  final newPath = await renameEntry(path, name);
  AppState.instance.pathsMoved({path: newPath});
  await scanMedia([path, newPath]);
  BrowserController.instance.refresh();
  return newPath;
}

Future<void> renameFlow(BuildContext context, FsEntry e) async {
  final name = await promptText(
    context,
    context.l10n.rename,
    initial: e.name,
    validate: validateName,
    ok: context.l10n.rename,
  );
  if (name == null || name == e.name) return;
  try {
    final newPath = await _rename(e.path, name);
    if (!context.mounted) return;
    showSnack(
      context,
      context.l10n.browserRenamedTo(baseName(newPath)),
      action: (
        context.l10n.viewerUndo,
        () async {
          try {
            await _rename(newPath, e.name);
          } on FileSystemException catch (err) {
            if (context.mounted) showSnack(context, err.message);
          }
        },
      ),
    );
  } on FileSystemException catch (err) {
    if (context.mounted) showSnack(context, err.message);
  }
}

Future<void> newFolderFlow(BuildContext context, String dir) async {
  final name = await promptText(
    context,
    context.l10n.browserNewFolder,
    validate: validateName,
    ok: context.l10n.browserCreate,
  );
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
    context.l10n.browserNewTextFile,
    initial: context.l10n.browserNewNoteFileName,
    validate: validateName,
    ok: context.l10n.browserCreate,
  );
  if (name == null) return;
  try {
    final path = await createTextFile(dir, name);
    BrowserController.instance.refresh();
    if (!context.mounted) return;
    final saf = await safDoc(path) != null;
    if (!context.mounted) return;
    if (saf) {
      // Android/data|obb: o editor não abre o caminho direto (o Android barra); vai pela cópia que grava de volta.
      await _openSafCopy(context, FsEntry(path: path, isDir: false, size: 0, modified: DateTime.now()));
    } else {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TextEditor(path: path)));
    }
  } on FileSystemException catch (err) {
    if (context.mounted) showSnack(context, err.message);
  }
}

final _leaving = <String>{}; // sendo apagados agora

/// Exclui (para a lixeira por padrão). Devolve o que foi mesmo removido.
/// [permanent]: apaga de vez mesmo com a lixeira ligada (Shift+Delete).
Future<Set<String>> deleteFlow(BuildContext context, List<String> paths, {bool permanent = false}) async {
  if (paths.isEmpty) return const {};
  final app = AppState.instance;
  // Android/data|obb (SAF) não vai para a lixeira: a lixeira só move arquivos comuns.
  final toTrash = app.settings.useTrash && !permanent && !(await Future.wait(paths.map(needsSaf))).any((x) => x);
  if (!context.mounted) return const {};
  final what = paths.length == 1
      ? context.l10n.browserQuotedName(baseName(paths.first))
      : context.l10n.nItems(paths.length);
  final ok = await confirm(
    context,
    toTrash ? context.l10n.browserTrashConfirmTitle : context.l10n.browserDeleteConfirmTitle,
    toTrash ? context.l10n.browserTrashConfirmBody(what) : context.l10n.browserDeleteConfirmBody(what),
    ok: toTrash ? context.l10n.browserMove : context.l10n.delete,
    destructive: !toTrash,
  );
  if (!ok || !context.mounted) return const {};
  final vault = joinPath(primaryRoot(), vaultFolderName);
  if (vaultExists(vault) && paths.any((p) => isWithin(p, vault) || isWithin(vault, p))) {
    final sure = await confirm(
      context,
      context.l10n.vaultFolderDeleteTitle,
      context.l10n.vaultFolderDeleteMessage,
      ok: context.l10n.vaultFolderDeleteAction,
      destructive: true,
    );
    if (!sure || !context.mounted) return const {};
  }
  // O app segue livre enquanto isto anda: quem já está sendo apagado não entra de novo.
  final busy = paths.where(_leaving.contains).toSet();
  if (busy.isNotEmpty) {
    paths = [
      for (final p in paths)
        if (!busy.contains(p)) p,
    ];
    if (paths.isEmpty) {
      showSnack(context, context.l10n.deleteAlready);
      return const {};
    }
  }
  _leaving.addAll(paths);
  BrowserController.instance.clearSelection(); // no fim apagaria a seleção que a pessoa fez nesse meio-tempo
  final trashed = <TrashItem>[];
  final l10n = context.l10n;
  final title = toTrash ? l10n.trashMoving : l10n.deleteRunning;
  final r = await runEach(context, title, paths, (p, now) async {
    if (toTrash) {
      trashed.add(await app.trash.moveToTrash(p));
    } else if (await safDoc(p) == null &&
        await FileSystemEntity.type(p, followLinks: false) == FileSystemEntityType.directory) {
      // Pasta grande demora: conta os arquivos e pode parar no meio.
      final job = deleteDirJob(p, (n) => now.tell(l10n.deleteItemsGone(n, formatCount(n))));
      now.onCancel = job.cancel;
      final failure = await job.result;
      now.onCancel = null;
      if (failure != null) throw failure;
    } else {
      await deletePermanently(p);
    }
    return true;
  });
  _leaving.removeAll(paths);
  final failed = r.failed, done = r.done.length;
  if (!toTrash) {
    Tags.instance.forget(r.done);
    await scanMedia(r.done);
  }
  StorageIndexService.instance.markDirty(paths);
  BrowserController.instance.refresh();
  // A tela que apagou pode ter fechado: o resultado aparece na que estiver aberta.
  final shown = context.mounted ? context : appNavigator.currentContext;
  if (shown != null && shown.mounted) {
    final l = shown.l10n;
    showSnack(
      shown,
      failed == 0
          ? (toTrash ? l.browserMovedToTrash(done) : l.browserDeletedCount(done))
          : l.browserFailedWithReason(failed, describeError(r.error!, l)),
      // Mandar para a lixeira tem volta: o atalho evita abrir a lixeira só para desfazer um toque errado.
      action: trashed.isEmpty ? null : (l.viewerUndo, () => restoreFlow(shown, trashed, quiet: true)),
    );
  }
  return r.done.toSet();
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
          title: Text(context.l10n.browserConflicts(conflicts), style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        ListTile(
          leading: const LineIcon(Icons.library_add_rounded),
          title: Text(context.l10n.browserKeepBoth),
          subtitle: Text(context.l10n.browserKeepBothHint),
          onTap: () => Navigator.pop(ctx, ConflictPolicy.keepBoth),
        ),
        ListTile(
          leading: const LineIcon(Icons.swap_horiz_rounded),
          title: Text(context.l10n.replace),
          onTap: () => Navigator.pop(ctx, ConflictPolicy.overwrite),
        ),
        ListTile(
          leading: const LineIcon(Icons.skip_next_rounded),
          title: Text(context.l10n.browserSkipDuplicates),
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

/// Reduz um PDF ou uma ou mais fotos.
Future<void> shrinkFlow(BuildContext context, List<String> paths) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) =>
        extensionOf(paths.first) == 'pdf' ? ShrinkPdfPage(path: paths.first) : ShrinkPhotosPage(paths: paths),
  ),
);

Future<void> compressFlow(BuildContext context, List<FsEntry> entries, String dir) async {
  if (entries.isEmpty) return;
  final suggested = entries.length == 1 ? entries.first.name : context.l10n.browserArchiveDefaultName;
  final options = await _packOptions(context, suggested);
  if (options == null || !context.mounted) return;
  final (name, password, format, level) = options;
  final suffix = '.${format.ext}';
  final outPath = await uniquePath(dir, name.toLowerCase().endsWith(suffix) ? name : '$name$suffix');
  final sources = [for (final e in entries) e.path];
  if (!context.mounted) return;
  final ok = await runJobDialog(
    context,
    context.l10n.browserCompressing,
    packJob(sources, outPath, format, password: password, level: level),
  );
  if (!ok) await deletePermanently(outPath).catchError((_) {}); // cancelado/falhou: não deixa um arquivo corrompido
  StorageIndexService.instance.markDirty([outPath]);
  BrowserController.instance.refresh();
  if (ok && password != null && context.mounted) {
    showSnack(context, context.l10n.browserPasswordArchiveCreated(format.label));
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
              (protect && pass.text.length < 4 ? ctx.l10n.browserPasswordTooShort : null) ??
              (protect && pass.text != again.text ? ctx.l10n.browserPasswordsMismatch : null);
          if (err != null) return setState(() => error = err);
          Navigator.pop(ctx, (name.text.trim(), protect && format.supportsPassword ? pass.text : null, format, level));
        }

        return AlertDialog(
          title: Text(ctx.l10n.compress),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: InputDecoration(labelText: ctx.l10n.name),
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
                  PackFormat.zip => ctx.l10n.browserZipHint,
                  PackFormat.sevenZ => ctx.l10n.browser7zHint,
                  PackFormat.tar => ctx.l10n.browserTarHint,
                }, style: Theme.of(ctx).textTheme.bodySmall),
                if (format == PackFormat.zip) ...[
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(ctx.l10n.browserCompression, style: Theme.of(ctx).textTheme.titleSmall),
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
                    title: Text(ctx.l10n.browserProtectWithPassword),
                    subtitle: Text(ctx.l10n.browserAesEncryption),
                    value: protect,
                    onChanged: (v) => setState(() => protect = v),
                  ),
                if (protect && format.supportsPassword) ...[
                  PasswordField(controller: pass, label: ctx.l10n.browserPassword),
                  const SizedBox(height: 12),
                  PasswordField(controller: again, label: ctx.l10n.browserRepeatPassword, onSubmitted: submit),
                ],
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.l10n.cancel)),
            FilledButton(onPressed: submit, child: Text(ctx.l10n.compress)),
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
      context.l10n.browserExtracting,
      // Teto = espaço livre do destino: um arquivo-bomba para ao encher o disco, não depois.
      unzipJob(zipPath, dest, password: password, maxBytes: AppState.instance.volumeOf(dest)?.free),
      onError: (e) => failure = e,
    );
    if (ok) {
      StorageIndexService.instance.markDirty([dest]);
      BrowserController.instance.refresh();
      if (context.mounted) showSnack(context, context.l10n.browserExtractedTo(AppState.instance.friendlyPath(dest)));
      return;
    }
    // Cancelou ou falhou: a pasta nova (nome único, só desta extração) sai junto.
    await deletePermanently(dest).catchError((_) {});
    if (failure == null || !isPasswordError(failure!) || !context.mounted) {
      if (failure != null && context.mounted) showSnack(context, context.l10n.browserCannotExtract('$failure'));
      return;
    }
    password = await promptText(
      context,
      password == null ? context.l10n.browserPasswordProtected : context.l10n.browserWrongPassword,
      label: context.l10n.browserPassword,
      ok: context.l10n.browserExtract,
      obscure: true,
    );
    if (password == null) return;
  }
}

/// Diálogo modal com progresso e botão Cancelar para um [Job]. Retorna true se concluiu.
Future<bool> runJobDialog<T>(BuildContext context, String title, Job<T> job, {void Function(Object)? onError}) async {
  var ok = false;
  final nav = Navigator.of(context);
  ModalRoute<void>? dialog;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    // PopScope: o "voltar" do Android não fecha o diálogo (o pop final fecharia a tela errada).
    builder: (ctx) {
      dialog = ModalRoute.of(ctx);
      return PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(title),
          content: const LinearProgressIndicator(),
          actions: [TextButton(onPressed: job.cancel, child: Text(ctx.l10n.cancel))],
        ),
      );
    },
  );
  final notice = TaskNotice(title, onCancel: job.cancel)..progress(context.l10n.browserInProgress);
  try {
    await job.result;
    ok = true;
    notice.finish(ok: true);
  } on JobCancelled {
    ok = false;
    notice.finish(ok: null);
  } catch (e) {
    notice.finish(ok: false, text: describeError(e));
    if (onError != null) {
      onError(e);
    } else if (context.mounted) {
      showSnack(context, context.l10n.browserErrorWith(describeError(e)));
    }
  } finally {
    // O cofre, ao trancar, pode já ter fechado este diálogo: outro pop fecharia a tela errada.
    final route = dialog;
    if (route == null || route.isCurrent) {
      nav.pop();
    } else if (route.isActive) {
      nav.removeRoute(route);
    }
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
              // Propriedades à vista no topo (antes só no fim da lista, fácil de não achar).
              trailing: IconButton(
                tooltip: context.l10n.details,
                icon: const LineIcon(Icons.info_outline_rounded),
                onPressed: () {
                  close();
                  showDetails(context, e);
                },
              ),
              onTap: () {
                close();
                showDetails(context, e);
              },
            ),
            const Divider(),
            if (e.isDir)
              ListTile(
                leading: const LineIcon(Icons.tab_rounded),
                title: Text(context.l10n.browserOpenInNewTab),
                onTap: () {
                  // Aberto por cima do navegador (etiqueta, busca): volta para ele, senão a janela nova não se vê.
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  Nav.instance.value = Nav.files;
                  ctrl.open(e.path, newTab: true);
                },
              ),
            if (!e.isDir)
              ListTile(
                leading: const LineIcon(Icons.open_in_new_rounded),
                title: Text(context.l10n.browserOpenWith),
                onTap: () {
                  close();
                  openExternally(context, e.path);
                },
              ),
            ListTile(
              leading: LineIcon(app.isPinned(e.path) ? Icons.push_pin_rounded : Icons.push_pin_outlined),
              title: Text(app.isPinned(e.path) ? context.l10n.browserUnpinFromTop : context.l10n.browserPinToTop),
              onTap: () {
                close();
                app.setPinned([e.path], pinned: !app.isPinned(e.path));
                ctrl.refresh(quiet: true);
              },
            ),
            ListTile(
              leading: const LineIcon(Icons.sell_rounded),
              title: Text(context.l10n.tags),
              onTap: () {
                close();
                showTagSheet(context, [e.path]);
              },
            ),
            ListTile(
              leading: const LineIcon(Icons.copy_rounded),
              title: Text(context.l10n.copy),
              onTap: () {
                close();
                app.setClipboard([e.path], cut: false);
              },
            ),
            ListTile(
              leading: const LineIcon(Icons.content_cut_rounded),
              title: Text(context.l10n.browserCut),
              onTap: () {
                close();
                app.setClipboard([e.path], cut: true);
              },
            ),
            ListTile(
              leading: const LineIcon(Icons.drive_file_rename_outline_rounded),
              title: Text(context.l10n.rename),
              onTap: () {
                close();
                renameFlow(context, e);
              },
            ),
            ListTile(
              leading: const LineIcon(Icons.drive_file_move_rounded),
              title: Text(context.l10n.moveTo),
              onTap: () {
                close();
                copyToFlow(context, [e.path], move: true);
              },
            ),
            ListTile(
              leading: const LineIcon(Icons.file_copy_rounded),
              title: Text(context.l10n.copyTo),
              onTap: () {
                close();
                copyToFlow(context, [e.path], move: false);
              },
            ),
            if (e.isDir)
              ListTile(
                leading: const LineIcon(Icons.difference_rounded),
                title: Text(context.l10n.compareWith),
                subtitle: Text(context.l10n.compareWithHint),
                onTap: () {
                  close();
                  compareFoldersFlow(context, e.path);
                },
              ),
            ListTile(
              leading: const LineIcon(Icons.link_rounded),
              title: Text(context.l10n.browserCopyPath),
              onTap: () {
                close();
                copyPathFlow(context, e.path);
              },
            ),
            if (!e.isDir)
              ListTile(
                leading: const LineIcon(Icons.open_in_browser_rounded),
                title: Text(context.l10n.browserOpenAs),
                onTap: () {
                  close();
                  openAsFlow(context, e);
                },
              ),
            if (!e.isDir)
              for (final a in mediaActions(context.l10n, e.path))
                ListTile(
                  leading: LineIcon(a.icon),
                  title: Text(a.label),
                  onTap: () {
                    close();
                    a.open(context, e.path);
                  },
                ),
            if (!e.isDir && FileKind.of(e.path) == FileKind.audio) ...[
              if (speechSupported)
                ListTile(
                  leading: const LineIcon(Icons.subtitles_rounded),
                  title: Text(context.l10n.speechAction),
                  onTap: () {
                    close();
                    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SpeechPage(path: e.path)));
                  },
                ),
              ListTile(
                leading: const LineIcon(Icons.playlist_add_rounded),
                title: Text(context.l10n.browserAddToPlaylist),
                onTap: () {
                  close();
                  addToPlaylist(context, [e.path]);
                },
              ),
              if (Platform.isAndroid)
                ListTile(
                  leading: const LineIcon(Icons.ring_volume_rounded),
                  title: Text(context.l10n.browserSetAsRingtone),
                  onTap: () {
                    close();
                    setAsRingtone(context, e.path);
                  },
                ),
            ],
            if (Platform.isAndroid)
              ListTile(
                leading: const LineIcon(Icons.add_to_home_screen_rounded),
                title: Text(context.l10n.browserAddToHomeScreen),
                onTap: () {
                  close();
                  pinShortcutFlow(context, e);
                },
              ),
            ListTile(
              leading: const LineIcon(Icons.travel_explore_rounded),
              title: Text(context.l10n.browserSearchWeb),
              onTap: () {
                close();
                webSearch(e);
              },
            ),
            if (!e.isDir && e.ext == 'pdf')
              ListTile(
                leading: const LineIcon(Icons.grid_view_rounded),
                title: Text(context.l10n.pdfPagesTool),
                onTap: () {
                  close();
                  organizeAndOpenPdf(context, e.path);
                },
              ),
            if (!e.isDir && (e.ext == 'pdf' || shrinkableExts.contains(e.ext)))
              ListTile(
                leading: const LineIcon(Icons.compress_rounded),
                title: Text(context.l10n.shrinkTool),
                onTap: () {
                  close();
                  shrinkFlow(context, [e.path]);
                },
              ),
            if (e.kind == FileKind.image && editableImageExts.contains(e.ext))
              ListTile(
                leading: const LineIcon(Icons.auto_fix_high_rounded),
                title: Text(context.l10n.browserEditImage),
                onTap: () {
                  close();
                  editImageFlow(context, e.path);
                },
              ),
            if (e.kind == FileKind.image && editableImageExts.contains(e.ext))
              ListTile(
                leading: const LineIcon(Icons.auto_awesome_rounded),
                title: Text(context.l10n.photoAiTitle),
                onTap: () {
                  close();
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PhotoAiPage(path: e.path)));
                },
              ),
            if (!e.isDir && collageExts.contains(e.ext)) ...[
              ListTile(
                leading: const LineIcon(Icons.face_retouching_off_rounded),
                title: Text(context.l10n.facesTitle),
                onTap: () {
                  close();
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HideFacesPage(path: e.path)));
                },
              ),
              ListTile(
                leading: const LineIcon(Icons.qr_code_scanner_rounded),
                title: Text(context.l10n.qrMenu),
                onTap: () {
                  close();
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => QrPage(path: e.path)));
                },
              ),
            ],
            if (!e.isDir && heicSupported && heicExts.contains(e.ext))
              ListTile(
                leading: const LineIcon(Icons.swap_horiz_rounded),
                title: Text(context.l10n.heicTitle),
                onTap: () {
                  close();
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HeicPage(paths: [e.path])));
                },
              ),
            if (e.kind == FileKind.image && !e.isDir && Platform.isAndroid)
              ListTile(
                leading: const LineIcon(Icons.wallpaper_rounded),
                title: Text(context.l10n.browserSetAs),
                subtitle: Text(context.l10n.browserSetAsHint),
                onTap: () {
                  close();
                  setAsFlow(context, e.path);
                },
              ),
            if (e.kind == FileKind.video && Platform.isAndroid)
              ListTile(
                leading: const LineIcon(Icons.movie_edit),
                title: Text(context.l10n.browserEditVideo),
                onTap: () {
                  close();
                  editVideoFlow(context, e.path);
                },
              ),
            if (!e.isDir && const {FileKind.video, FileKind.audio, FileKind.image}.contains(e.kind))
              ListTile(
                leading: const LineIcon(Icons.cast_rounded),
                title: Text(context.l10n.browserCastToTv),
                onTap: () {
                  close();
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CastPage(path: e.path)));
                },
              ),
            if (!e.isDir && printable([e.path]))
              ListTile(
                leading: const LineIcon(Icons.print_rounded),
                title: Text(context.l10n.printTitle),
                onTap: () {
                  close();
                  printFlow(context, [e.path]);
                },
              ),
            ListTile(
              leading: const LineIcon(Icons.share_rounded),
              title: Text(context.l10n.share),
              onTap: () {
                close();
                shareEntries([e], context: context);
              },
            ),
            ListTile(
              leading: const LineIcon(Icons.send_to_mobile_rounded),
              title: Text(context.l10n.browserSendToDevice),
              onTap: () {
                close();
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NearbyPage(paths: [e.path])));
              },
            ),
            if (e.ext == 'apk')
              ListTile(
                leading: const LineIcon(Icons.folder_zip_outlined),
                title: Text(context.l10n.browserViewContents),
                onTap: () {
                  close();
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ZipViewer(path: e.path)));
                },
              ),
            if (isArchivePath(e.path)) ...[
              ListTile(
                leading: const LineIcon(Icons.unarchive_rounded),
                title: Text(context.l10n.browserExtractHere),
                onTap: () {
                  close();
                  extractFlow(context, e.path);
                },
              ),
              ListTile(
                leading: const LineIcon(Icons.drive_folder_upload_rounded),
                title: Text(context.l10n.browserExtractToEllipsis),
                onTap: () {
                  close();
                  extractToFlow(context, e.path);
                },
              ),
            ] else
              ListTile(
                leading: const LineIcon(Icons.folder_zip_rounded),
                title: Text(context.l10n.browserCompressZip7z),
                onTap: () {
                  close();
                  compressFlow(context, [e], parentOf(e.path));
                },
              ),
            ListTile(
              leading: LineIcon(app.isBookmarked(e.path) ? Icons.star_rounded : Icons.star_outline_rounded),
              title: Text(
                app.isBookmarked(e.path) ? context.l10n.browserRemoveBookmark : context.l10n.browserAddBookmark,
              ),
              onTap: () {
                close();
                app.toggleBookmark(e.path);
              },
            ),
            ListTile(
              leading: const LineIcon(Icons.visibility_off_rounded),
              title: Text(context.l10n.browserHideFromList),
              onTap: () {
                close();
                hideFromListFlow(context, [e.path]);
              },
            ),
            ListTile(
              leading: const LineIcon(Icons.info_outline_rounded),
              title: Text(context.l10n.details),
              onTap: () {
                close();
                showDetails(context, e);
              },
            ),
            ListTile(
              leading: LineIcon(Icons.delete_outline_rounded, color: Theme.of(ctx).colorScheme.error),
              title: Text(context.l10n.delete, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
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
  if (e == null) return showSnack(context, context.l10n.browserNotFound(AppState.instance.friendlyPath(path)));
  e.isDir ? Nav.instance.openFolder(path) : await openEntry(context, e);
}
