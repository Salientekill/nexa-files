import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show Uint8List, consolidateHttpClientResponseBytes;

import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'google_auth.dart';
import 'remote_fs.dart';
import 'remote_stream.dart';
import 'sftp_webdav.dart' show rangeHeader, rangeStart;

// Google Drive (API REST v3) no mesmo formato dos outros servidores: caminhos "/Pasta/arquivo".
// O Drive identifica tudo por id e aceita nomes repetidos, então cada listagem guarda caminho -> id;
// nomes repetidos na mesma pasta ganham " (2)" e "/" dentro do nome vira "／".

const _api = 'www.googleapis.com';
const _folder = 'application/vnd.google-apps.folder';
const _fields = 'nextPageToken,files(id,name,mimeType,size,modifiedTime,thumbnailLink)';

/// Documentos do Google não têm bytes próprios: são exportados para o formato do Office.
const googleExports = {
  'application/vnd.google-apps.document': (
    'docx',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  ),
  'application/vnd.google-apps.spreadsheet': (
    'xlsx',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  ),
  'application/vnd.google-apps.presentation': (
    'pptx',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  ),
  'application/vnd.google-apps.drawing': ('png', 'image/png'),
};

/// Nome exibido para um item do Drive (sem "/" e com a extensão do formato exportado).
String driveDisplayName(String name, String mime) {
  final clean = name.replaceAll('/', '／');
  final ext = googleExports[mime]?.$1;
  return ext == null || clean.toLowerCase().endsWith('.$ext') ? clean : '$clean.$ext';
}

class DriveFs implements RemoteFs, RangeReader {
  DriveFs(this._token);

  final TokenSource _token;
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  final _ids = <String, ({String id, String mime})>{'/': (id: 'root', mime: _folder)};

  Future<HttpClientResponse> _send(
    String method,
    String path, {
    Map<String, String> query = const {},
    Map<String, String> headers = const {},
    Object? json,
    String host = _api,
  }) async {
    final uri = Uri.https(host, path, {...query, 'supportsAllDrives': 'true'});
    String? stale;
    for (var attempt = 0; ; attempt++) {
      final token = await _token(stale: stale);
      final req = await _client.openUrl(method, uri);
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      headers.forEach(req.headers.set);
      if (json != null) {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(json));
      }
      final res = await req.close();
      if (res.statusCode == 401 && attempt == 0) {
        await res.drain<void>();
        stale = token; // token vencido: renova e tenta uma vez
        continue;
      }
      if (res.statusCode >= 300) throw await _error(res, path);
      return res;
    }
  }

  /// Miniatura pronta do Google (poucos KB). Null se não houver ou falhar: a lista mostra o ícone.
  Future<Uint8List?> thumbnail(RemoteEntry entry) async {
    final uri = Uri.tryParse(entry.thumb ?? '');
    // O pedido leva a chave da conta: só vai para endereços do próprio Google.
    if (uri == null || !uri.isScheme('https') || !uri.host.endsWith('.googleusercontent.com')) return null;
    try {
      final req = await _client.getUrl(uri);
      req
        ..followRedirects = false
        ..headers.set(HttpHeaders.authorizationHeader, 'Bearer ${await _token()}');
      final res = await req.close();
      if (res.statusCode == 200) return await consolidateHttpClientResponseBytes(res);
      await res.drain<void>();
    } on Object {
      // sem internet ou endereço vencido
    }
    return null;
  }

  static Future<FileSystemException> _error(HttpClientResponse res, String path) async {
    final text = await utf8.decoder.bind(res).join();
    String? msg;
    try {
      msg = ((jsonDecode(text) as Map)['error'] as Map?)?['message'] as String?;
    } on Object {
      // corpo não JSON
    }
    return FileSystemException('Google Drive: ${msg ?? 'HTTP ${res.statusCode}'}', path);
  }

  Future<Map<String, dynamic>> _json(HttpClientResponse res) async =>
      jsonDecode(await utf8.decoder.bind(res).join()) as Map<String, dynamic>;

  /// id do caminho: do cache das listagens ou, se faltar, procurando nome a nome a partir da raiz.
  Future<({String id, String mime})> _resolve(String path) async {
    final known = _ids[path];
    if (known != null) return known;
    await list(remoteParent(path));
    return _ids[path] ?? (throw FileSystemException(currentL10n.networkDriveNotFound, path));
  }

  /// E-mail da conta conectada (nome do servidor salvo).
  Future<String> email() async {
    final j = await _json(await _send('GET', '/drive/v3/about', query: {'fields': 'user(emailAddress)'}));
    return (j['user'] as Map?)?['emailAddress'] as String? ?? '';
  }

  @override
  Future<List<RemoteEntry>> list(String path) async {
    final folder = await _resolve(path);
    _ids.removeWhere((p, _) => p != '/' && remoteParent(p) == path);
    final out = <RemoteEntry>[];
    final seen = <String>{};
    String? page;
    do {
      final j = await _json(
        await _send(
          'GET',
          '/drive/v3/files',
          query: {
            'q': "'${folder.id}' in parents and trashed = false",
            'fields': _fields,
            'pageSize': '1000',
            'orderBy': 'folder,name',
            'includeItemsFromAllDrives': 'true',
            'pageToken': ?page,
          },
        ),
      );
      for (final f in (j['files'] as List).cast<Map<String, dynamic>>()) {
        final mime = f['mimeType'] as String? ?? '';
        var name = driveDisplayName(f['name'] as String? ?? '', mime);
        for (var n = 2; !seen.add(name); n++) {
          name = '${driveDisplayName(f['name'] as String? ?? '', mime)} ($n)';
        }
        final child = remoteJoin(path, name);
        _ids[child] = (id: f['id'] as String, mime: mime);
        out.add(
          RemoteEntry(
            path: child,
            isDir: mime == _folder,
            size: int.tryParse(f['size'] as String? ?? '') ?? 0,
            modified: DateTime.tryParse(f['modifiedTime'] as String? ?? ''),
            thumb: f['thumbnailLink'] as String?,
          ),
        );
      }
      page = j['nextPageToken'] as String?;
    } while (page != null);
    return out;
  }

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) async {
    final f = await _resolve(entry.path);
    final export = googleExports[f.mime];
    if (export == null && f.mime.startsWith('application/vnd.google-apps.')) {
      throw FileSystemException(currentL10n.networkDriveCannotDownload, entry.path);
    }
    await saveRemote(
      entry,
      localDir,
      resume: resume,
      onBytes: onBytes,
      open: (offset) async => export == null
          ? rangeStart(
              await _send('GET', '/drive/v3/files/${f.id}', query: {'alt': 'media'}, headers: rangeHeader(offset)),
              offset,
            )
          : (await _send('GET', '/drive/v3/files/${f.id}/export', query: {'mimeType': export.$2}), 0),
    );
  }

  @override
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end) async {
    final f = await _resolve(entry.path);
    final res = await _send('GET', '/drive/v3/files/${f.id}', query: {'alt': 'media'}, headers: rangeOf(start, end));
    return partialBody(res, start);
  }

  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) async {
    final parent = await _resolve(remoteDir);
    final target = remoteJoin(remoteDir, name ?? baseName(localFile));
    if (!_ids.keys.any((p) => p != '/' && remoteParent(p) == remoteDir)) await list(remoteDir);
    // O Drive aceita nomes repetidos: o de mesmo nome recebe uma versão nova em vez de virar duplicata.
    final old = _ids[target];
    final replace = old != null && !old.mime.startsWith('application/vnd.google-apps.') ? '/${old.id}' : '';
    final file = File(localFile);
    final length = await file.length();
    // Envio "resumable": a sessão é aberta com o token e os bytes vão por streaming, sem carregar na RAM.
    final start = await _send(
      replace.isEmpty ? 'POST' : 'PATCH',
      '/upload/drive/v3/files$replace',
      query: {'uploadType': 'resumable', 'fields': 'id,mimeType'},
      json: replace.isNotEmpty
          ? const <String, Object>{}
          : {
              'name': baseName(target),
              'parents': [parent.id],
            },
    );
    await start.drain<void>();
    final session = start.headers.value(HttpHeaders.locationHeader);
    if (session == null) throw FileSystemException(currentL10n.networkDriveUploadNotStarted, localFile);
    final req = await _client.putUrl(Uri.parse(session));
    req.contentLength = length;
    await req.addStream(counted(file.openRead(), onBytes));
    final res = await req.close();
    if (res.statusCode >= 300) throw await _error(res, localFile);
    final j = await _json(res);
    _ids[target] = (id: j['id'] as String, mime: j['mimeType'] as String? ?? '');
  }

  @override
  Future<void> mkdir(String path) async {
    final parent = await _resolve(remoteParent(path));
    final j = await _json(
      await _send(
        'POST',
        '/drive/v3/files',
        query: {'fields': 'id'},
        json: {
          'name': baseName(path),
          'mimeType': _folder,
          'parents': [parent.id],
        },
      ),
    );
    _ids[path] = (id: j['id'] as String, mime: _folder);
  }

  /// Vai para a lixeira do Drive (recuperável por 30 dias), como o próprio app do Drive faz.
  @override
  Future<void> delete(RemoteEntry entry) async {
    final f = await _resolve(entry.path);
    await (await _send('PATCH', '/drive/v3/files/${f.id}', json: {'trashed': true})).drain<void>();
    _ids.removeWhere((p, _) => p == entry.path || p.startsWith('${entry.path}/'));
  }

  @override
  Future<void> rename(RemoteEntry entry, String newName) async {
    final f = await _resolve(entry.path);
    await (await _send('PATCH', '/drive/v3/files/${f.id}', json: {'name': newName})).drain<void>();
    _ids.removeWhere((p, _) => p == entry.path || p.startsWith('${entry.path}/')); // relistados sob o nome novo
  }

  @override
  Future<void> close() async => _client.close(force: true);
}
