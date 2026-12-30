import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/platform_bridge.dart';
import '../core/app_state.dart';
import '../core/archive_ops.dart' show isArchivePath;
import '../core/file_kinds.dart';
import '../core/format.dart';
import '../core/fs.dart';
import '../core/jobs.dart';
import '../core/share_in.dart';
import '../core/text_encoding.dart' show looksLikeText;
import '../l10n/l10n.dart';
import 'browser/entry_actions.dart';
import 'network/nearby_page.dart';
import 'tools/downloader_page.dart';
import 'viewers/apk_station_page.dart';
import 'viewers/text_editor.dart';
import 'viewers/zip_viewer.dart';
import 'widgets/common.dart';
import 'widgets/folder_picker_page.dart';
import 'speech/speech_page.dart';
import 'widgets/line_icon.dart';

const incomingChannel = MethodChannel('nexa/intent'); // ver IncomingBridge.kt

/// Arquivo recebido de outro app (content://), ainda não copiado.
typedef IncomingItem = ({String uri, String name, int size});

List<IncomingItem> incomingItems(Object? raw) => [
  for (final m in (raw as List? ?? const []).cast<Map>())
    (
      uri: m['uri'] as String,
      name: m['name'] as String? ?? currentL10n.uiUnnamedFile,
      size: (m['size'] as num?)?.toInt() ?? -1,
    ),
];

/// Copia os recebidos para o cache do app (no lado nativo, por stream), com diálogo e Cancelar.
Future<List<String>?> fetchIncoming(BuildContext context, List<IncomingItem> items) async {
  List<String>? out;
  final job = Job.wrap(
    incomingChannel
        .invokeListMethod<String>('fetch', {
          'uris': [for (final i in items) i.uri],
        })
        .then((v) => out = v),
    onCancel: () => incomingChannel.invokeMethod('cancelFetch'),
  );
  final total = items.fold<int>(0, (s, i) => s + (i.size > 0 ? i.size : 0));
  final what = items.length == 1 ? items.first.name : context.l10n.nFiles(items.length);
  final ok = await runJobDialog(
    context,
    total > 0 ? context.l10n.uiReceivingSize(formatBytes(total), what) : context.l10n.uiReceiving(what),
    job,
    onError: (e) {
      if (context.mounted) showSnack(context, context.l10n.uiReadFailed('${e is PlatformException ? e.message : e}'));
    },
  );
  return ok ? out : null;
}

/// Escolhe a pasta (começa na última usada) e copia/move [paths] com o tratamento de nomes repetidos.
Future<void> saveToFolderFlow(
  BuildContext context,
  FutureOr<List<String>?> Function() paths, {
  required bool move,
}) async {
  final app = AppState.instance;
  final last = app.settings.lastSaveDir;
  final fallback = downloadDir();
  final start = last.isNotEmpty && Directory(last).existsSync()
      ? last
      : (Directory(fallback).existsSync() ? fallback : app.home);
  final dest = await pickFolder(context, title: context.l10n.uiSaveIn, start: start, ok: context.l10n.uiSaveHere);
  if (dest == null || !context.mounted) return;
  app.updateSettings(app.settings.copyWith(lastSaveDir: dest));
  final sources = await paths();
  if (sources == null || sources.isEmpty || !context.mounted) return;
  if (await transferFlow(context, sources, dest, move: move) && context.mounted) {
    showSnack(context, context.l10n.uiSavingTo(app.friendlyPath(dest)));
  }
}

/// Abre um arquivo recebido: APK na estação; o resto no visualizador do Nexa. [fromCache]: a cópia
/// temporária não é o arquivo do usuário, então extrair/salvar vai para Downloads.
Future<void> openReceived(BuildContext context, String path, {required bool fromCache}) async {
  final entry = await statEntry(path);
  if (entry == null || entry.isDir || !context.mounted) return;
  Widget? page;
  if (entry.ext == 'apk') {
    page = ApkStationPage(entry: entry);
  } else if (fromCache && isArchivePath(path)) {
    page = ZipViewer(path: path, extractTo: downloadDir());
  } else if (fromCache && FileKind.textExts.contains(entry.ext)) {
    page = TextEditor(path: path, copyTo: downloadDir());
  } else if (entry.kind == FileKind.other && await looksLikeText(path)) {
    // Extensão que ninguém conhece: melhor mostrar o texto do que uma lista de apps que não o abrem.
    page = TextEditor(path: path, copyTo: fromCache ? downloadDir() : null);
  }
  if (!context.mounted) return;
  if (page == null) {
    await openEntry(context, entry);
    return;
  }
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page!));
}

enum _ShareAction { save, nearby, open, speech, saveText, download }

/// Folha do "Salvar no Nexa": o que fazer com o que outro app compartilhou.
Future<void> showShareSheet(BuildContext context, List<IncomingItem> items, String? text, String? subject) async {
  final body = text?.trim() ?? '';
  final url = items.isEmpty ? sharedUrl(body) : null;
  if (items.isEmpty && body.isEmpty) return showSnack(context, context.l10n.uiNothingShared);
  final total = items.fold<int>(0, (s, i) => s + (i.size > 0 ? i.size : 0));
  final action = await showModalBottomSheet<_ShareAction>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      ListTile tile(IconData icon, String title, _ShareAction a, {String? subtitle}) => ListTile(
        leading: LineIcon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: () => Navigator.pop(ctx, a),
      );
      final last = AppState.instance.settings.lastSaveDir;
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  items.isEmpty ? context.l10n.uiReceivedText : context.l10n.uiReceivedFiles(items.length),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: total > 0 ? Text(formatBytes(total)) : null,
              ),
              for (final i in items.take(4))
                ListTile(
                  dense: true,
                  leading: FileIcon(path: i.name, isDir: false, size: 32, local: false),
                  title: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: i.size >= 0 ? Text(formatBytes(i.size)) : null,
                ),
              if (items.length > 4) ListTile(dense: true, title: Text(context.l10n.uiAndMore(items.length - 4))),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: Text(body, maxLines: 4, overflow: TextOverflow.ellipsis),
                  ),
                ),
              const Divider(),
              if (items.isNotEmpty) ...[
                if (speechSupported && items.length == 1 && FileKind.of(items.first.name) == FileKind.audio)
                  tile(Icons.subtitles_rounded, context.l10n.speechAction, _ShareAction.speech),
                tile(
                  Icons.save_alt_rounded,
                  context.l10n.uiSaveToNexa,
                  _ShareAction.save,
                  subtitle: last.isEmpty ? null : context.l10n.uiLastFolder(AppState.instance.friendlyPath(last)),
                ),
                tile(Icons.send_to_mobile_rounded, context.l10n.uiSendToDevice, _ShareAction.nearby),
                if (items.length == 1) tile(Icons.open_in_new_rounded, context.l10n.open, _ShareAction.open),
              ] else ...[
                tile(
                  Icons.note_add_rounded,
                  context.l10n.uiSaveAsText,
                  _ShareAction.saveText,
                  subtitle: textFileName(body, subject: subject),
                ),
                if (url != null)
                  tile(Icons.download_rounded, context.l10n.uiDownloadWithDownloader, _ShareAction.download),
              ],
            ],
          ),
        ),
      );
    },
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _ShareAction.save:
      await saveToFolderFlow(context, () => fetchIncoming(context, items), move: true);
    case _ShareAction.nearby:
      final paths = await fetchIncoming(context, items);
      if (paths != null && context.mounted) {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NearbyPage(paths: paths)));
      }
    case _ShareAction.open:
      final paths = await fetchIncoming(context, items);
      if (paths != null && paths.isNotEmpty && context.mounted) {
        await openReceived(context, paths.first, fromCache: true);
      }
    case _ShareAction.speech:
      final paths = await fetchIncoming(context, items);
      if (paths != null && paths.isNotEmpty && context.mounted) {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SpeechPage(path: paths.first)));
      }
    case _ShareAction.saveText:
      await saveToFolderFlow(context, () async {
        final dir = Directory(joinPath((await appTempDir()).path, 'incoming-text'));
        await dir.create(recursive: true);
        final file = File(joinPath(dir.path, textFileName(body, subject: subject)));
        await file.writeAsString(text!);
        return [file.path];
      }, move: true);
    case _ShareAction.download:
      startDownload(url!);
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DownloaderPage()));
  }
}

/// Outro app pediu um arquivo (GET_CONTENT/OPEN_DOCUMENT): navega pelas pastas mostrando só os tipos
/// aceitos e devolve a escolha (ou o cancelamento) ao lado nativo, que fecha esta tela.
Future<void> pickForOtherApp(BuildContext context, List<String> mimes, {required bool multiple}) async {
  final paths = await pickFilesInFolders(
    context,
    title: multiple ? context.l10n.uiPickFiles : context.l10n.uiPickFile,
    accept: (p) => mimeAccepted(p, mimes),
    multiple: multiple,
  );
  await incomingChannel.invokeMethod('pickResult', {'paths': paths});
}
