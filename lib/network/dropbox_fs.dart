import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../core/fs.dart';
import 'google_auth.dart' show TokenSource;
import 'remote_fs.dart';
import 'remote_stream.dart';
import 'sftp_webdav.dart' show rangeHeader, rangeStart;

// Dropbox (API v2) no mesmo formato dos outros servidores: caminhos "/Pasta/arquivo".
// Diferente do Drive, o Dropbox já identifica tudo pelo caminho (a raiz é "" na API).

const _api = 'api.dropboxapi.com';
const _content = 'content.dropboxapi.com';

/// Caminho do Nexa ("/Pasta") no formato da API (a raiz vira "").
String dropboxApiPath(String path) => path == '/' ? '' : path;

/// Item da listagem do Dropbox; null para item excluído ou desconhecido.
RemoteEntry? dropboxEntry(Map<String, dynamic> j) {
  final tag = j['.tag'] as String?;
  final path = j['path_display'] as String? ?? j['path_lower'] as String?;
  if ((tag != 'file' && tag != 'folder') || path == null || path.isEmpty) return null;
  return RemoteEntry(
    path: path,
    isDir: tag == 'folder',
    size: (j['size'] as num?)?.toInt() ?? 0,
    modified: DateTime.tryParse(j['server_modified'] as String? ?? ''),
  );
}

/// O cabeçalho Dropbox-API-Arg só aceita ASCII: caracteres fora dele vão escapados como \uXXXX.
String dropboxApiArg(Map<String, Object?> arg) => jsonEncode(arg)
    .replaceAllMapped(RegExp(r'[^\x00-\x7f]'), (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}');

class DropboxFs implements RemoteFs, RangeReader {
  DropboxFs(this._token);

  final TokenSource _token;
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);

  Future<HttpClientResponse> _send(
    String path, {
    String host = _api,
    Object? json,
    Map<String, Object?>? apiArg,
    Map<String, String> headers = const {},
    Stream<List<int>>? body,
    int? bodyLength,
  }) async {
    final uri = Uri.https(host, path);
    String? stale;
    for (var attempt = 0; ; attempt++) {
      final token = await _token(stale: stale);
      final req = await _client.postUrl(uri);
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      headers.forEach(req.headers.set);
      if (apiArg != null) {
        req.headers.set('Dropbox-API-Arg', dropboxApiArg(apiArg));
        req.headers.contentType = ContentType('application', 'octet-stream');
        if (bodyLength != null) req.contentLength = bodyLength;
        if (body != null) await req.addStream(body);
      } else {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(json)); // null = endpoints sem argumento (ex.: get_current_account)
      }
      final res = await req.close();
      // Com corpo em streaming não dá para repetir: o fluxo já foi consumido no primeiro envio.
      if (res.statusCode == 401 && attempt == 0 && body == null) {
        await res.drain<void>();
        stale = token; // token vencido: renova e tenta uma vez
        continue;
      }
      if (res.statusCode >= 300) throw await _error(res, path);
      return res;
    }
  }

  static Future<FileSystemException> _error(HttpClientResponse res, String path) async {
    final text = await utf8.decoder.bind(res).join();
    String? msg;
    try {
      msg = (jsonDecode(text) as Map)['error_summary'] as String?;
    } on Object {
      // corpo não JSON
    }
    return FileSystemException('Dropbox: ${msg ?? 'HTTP ${res.statusCode}'}', path);
  }

  Future<Map<String, dynamic>> _json(HttpClientResponse res) async =>
      jsonDecode(await utf8.decoder.bind(res).join()) as Map<String, dynamic>;

  /// E-mail da conta conectada (nome do servidor salvo).
  Future<String> email() async {
    final j = await _json(await _send('/2/users/get_current_account'));
    return j['email'] as String? ?? '';
  }

  @override
  Future<List<RemoteEntry>> list(String path) async {
    final out = <RemoteEntry>[];
    var j = await _json(
      await _send('/2/files/list_folder', json: {'path': dropboxApiPath(path), 'include_deleted': false}),
    );
    while (true) {
      for (final e in (j['entries'] as List).cast<Map<String, dynamic>>()) {
        final entry = dropboxEntry(e);
        if (entry != null) out.add(entry);
      }
      if (j['has_more'] != true) break;
      j = await _json(await _send('/2/files/list_folder/continue', json: {'cursor': j['cursor']}));
    }
    out.sort((a, b) {
      if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return out;
  }

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) async {
    await saveRemote(
      entry,
      localDir,
      resume: resume,
      onBytes: onBytes,
      open: (offset) async => rangeStart(
        await _send(
          '/2/files/download',
          host: _content,
          apiArg: {'path': entry.path},
          headers: rangeHeader(offset),
          bodyLength: 0,
        ),
        offset,
      ),
    );
  }

  @override
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end) async {
    final res = await _send(
      '/2/files/download',
      host: _content,
      apiArg: {'path': entry.path},
      headers: rangeOf(start, end),
      bodyLength: 0,
    );
    return partialBody(res, start);
  }

  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) async {
    final file = File(localFile);
    final length = await file.length();
    final commit = {
      'path': remoteJoin(remoteDir, name ?? baseName(localFile)),
      'mode': 'overwrite',
      'autorename': false,
      'mute': true,
    };
    // Envio único aceita até 150 MB; acima disso (e já a partir de 32 MB, para não recomeçar do
    // zero numa queda) vai por sessão em pedaços, em streaming, sem carregar na RAM.
    const chunk = 8 << 20;
    if (length <= 32 << 20) {
      final res = await _send(
        '/2/files/upload',
        host: _content,
        apiArg: commit,
        body: counted(file.openRead(), onBytes),
        bodyLength: length,
      );
      await res.drain<void>();
      return;
    }
    final raf = await file.open();
    try {
      String? session;
      var offset = 0;
      while (offset < length) {
        final size = min(chunk, length - offset);
        final last = offset + size == length;
        await raf.setPosition(offset);
        final data = counted(raf.read(size).asStream(), onBytes);
        if (session == null && !last) {
          final j = await _json(
            await _send(
              '/2/files/upload_session/start',
              host: _content,
              apiArg: {'close': false},
              body: data,
              bodyLength: size,
            ),
          );
          session = j['session_id'] as String;
        } else if (!last) {
          final res = await _send(
            '/2/files/upload_session/append_v2',
            host: _content,
            apiArg: {
              'cursor': {'session_id': session, 'offset': offset},
              'close': false,
            },
            body: data,
            bodyLength: size,
          );
          await res.drain<void>();
        } else {
          final res = await _send(
            '/2/files/upload_session/finish',
            host: _content,
            apiArg: {
              'cursor': {'session_id': session, 'offset': offset},
              'commit': commit,
            },
            body: data,
            bodyLength: size,
          );
          await res.drain<void>();
        }
        offset += size;
      }
    } finally {
      await raf.close();
    }
  }

  @override
  Future<void> mkdir(String path) async {
    final res = await _send('/2/files/create_folder_v2', json: {'path': path, 'autorename': false});
    await res.drain<void>();
  }

  /// Vai para os excluídos do Dropbox (recuperável), como o próprio app do Dropbox faz.
  @override
  Future<void> delete(RemoteEntry entry) async {
    final res = await _send('/2/files/delete_v2', json: {'path': entry.path});
    await res.drain<void>();
  }

  @override
  Future<void> rename(RemoteEntry entry, String newName) async {
    final res = await _send(
      '/2/files/move_v2',
      json: {'from_path': entry.path, 'to_path': remoteJoin(remoteParent(entry.path), newName), 'autorename': false},
    );
    await res.drain<void>();
  }

  @override
  Future<void> close() async => _client.close(force: true);
}
