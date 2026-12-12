import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../core/app_state.dart';
import '../core/archive_ops.dart' show isArchivePath;
import '../core/file_kinds.dart';
import '../core/format.dart';
import '../core/fs.dart';
import '../core/jobs.dart';
import '../core/share_in.dart';
import 'browser/entry_actions.dart';
import 'network/nearby_page.dart';
import 'tools/downloader_page.dart';
import 'viewers/apk_station_page.dart';
import 'viewers/text_editor.dart';
import 'viewers/zip_viewer.dart';
import 'widgets/common.dart';
import 'widgets/folder_picker_page.dart';

const incomingChannel = MethodChannel('nexa/intent'); // ver IncomingBridge.kt

/// Arquivo recebido de outro app (content://), ainda não copiado.
typedef IncomingItem = ({String uri, String name, int size});

List<IncomingItem> incomingItems(Object? raw) => [
  for (final m in (raw as List? ?? const []).cast<Map>())
    (uri: m['uri'] as String, name: m['name'] as String? ?? 'arquivo', size: (m['size'] as num?)?.toInt() ?? -1),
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
  final what = items.length == 1 ? items.first.name : plural(items.length, 'arquivo', 'arquivos');
  final ok = await runJobDialog(
    context,
    'Recebendo $what${total > 0 ? ' (${formatBytes(total)})' : ''}…',
    job,
    onError: (e) {
      if (context.mounted) showSnack(context, 'Não foi possível ler: ${e is PlatformException ? e.message : e}');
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
  final dest = await pickFolder(context, title: 'Salvar em', start: start, ok: 'Salvar aqui');
  if (dest == null || !context.mounted) return;
  app.updateSettings(app.settings.copyWith(lastSaveDir: dest));
  final sources = await paths();
  if (sources == null || sources.isEmpty || !context.mounted) return;
  if (await transferFlow(context, sources, dest, move: move) && context.mounted) {
    showSnack(context, 'Salvando em ${app.friendlyPath(dest)}');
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
  }
  if (page == null) return openEntry(context, entry);
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page!));
}

enum _ShareAction { save, nearby, open, saveText, download }

/// Folha do "Salvar no Nexa": o que fazer com o que outro app compartilhou.
Future<void> showShareSheet(BuildContext context, List<IncomingItem> items, String? text, String? subject) async {
  final body = text?.trim() ?? '';
  final url = items.isEmpty ? sharedUrl(body) : null;
  if (items.isEmpty && body.isEmpty) return showSnack(context, 'Nada que dê para salvar foi compartilhado');
  final total = items.fold<int>(0, (s, i) => s + (i.size > 0 ? i.size : 0));
  final action = await showModalBottomSheet<_ShareAction>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      ListTile tile(IconData icon, String title, _ShareAction a, {String? subtitle}) => ListTile(
        leading: Icon(icon),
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
                  items.isEmpty ? 'Texto recebido' : plural(items.length, 'arquivo recebido', 'arquivos recebidos'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: total > 0 ? Text(formatBytes(total)) : null,
              ),
              for (final i in items.take(4))
                ListTile(
                  dense: true,
                  leading: FileIcon(path: i.name, isDir: false, size: 32),
                  title: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: i.size >= 0 ? Text(formatBytes(i.size)) : null,
                ),
              if (items.length > 4) ListTile(dense: true, title: Text('e mais ${items.length - 4}…')),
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
                tile(
                  Icons.save_alt_rounded,
                  'Salvar no Nexa',
                  _ShareAction.save,
                  subtitle: last.isEmpty ? null : 'Última pasta: ${AppState.instance.friendlyPath(last)}',
                ),
                tile(Icons.send_to_mobile_rounded, 'Enviar para aparelho', _ShareAction.nearby),
                if (items.length == 1) tile(Icons.open_in_new_rounded, 'Abrir', _ShareAction.open),
              ] else ...[
                tile(
                  Icons.note_add_rounded,
                  'Salvar como texto (.txt)',
                  _ShareAction.saveText,
                  subtitle: textFileName(body, subject: subject),
                ),
                if (url != null) tile(Icons.download_rounded, 'Baixar com o Downloader', _ShareAction.download),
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
    case _ShareAction.saveText:
      await saveToFolderFlow(context, () async {
        final dir = Directory(joinPath((await getTemporaryDirectory()).path, 'incoming-text'));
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
    title: multiple ? 'Escolher arquivos' : 'Escolher arquivo',
    accept: (p) => mimeAccepted(p, mimes),
    multiple: multiple,
  );
  await incomingChannel.invokeMethod('pickResult', {'paths': paths});
}
