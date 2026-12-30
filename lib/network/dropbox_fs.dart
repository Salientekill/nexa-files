import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../core/fs.dart';
import 'cloud_http.dart';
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

/// Item da listagem de [folder]; null para item excluído ou desconhecido. O caminho sai da pasta aberta: no que a API
/// devolve, só o último nome tem as maiúsculas garantidas.
RemoteEntry? dropboxEntry(Map<String, dynamic> j, String folder) {
  final tag = j['.tag'] as String?, name = j['name'] as String? ?? '';
  if ((tag != 'file' && tag != 'folder') || name.isEmpty) return null;
  return RemoteEntry(
    path: remoteJoin(folder, name),
    isDir: tag == 'folder',
    size: (j['size'] as num?)?.toInt() ?? 0,
    modified: DateTime.tryParse(j['server_modified'] as String? ?? ''),
  );
}

/// O cabeçalho Dropbox-API-Arg só aceita ASCII: caracteres fora dele vão escapados como \uXXXX.
String dropboxApiArg(Map<String, Object?> arg) => jsonEncode(arg)
    .replaceAllMapped(RegExp(r'[^\x00-\x7e]'), (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}');

class DropboxFs implements RemoteFs, RangeReader {
  DropboxFs(TokenSource token, {Uri Function(Uri uri)? reroute})
    : _http = CloudHttp('Dropbox', token, (j) => j['error_summary'] as String?, reroute: reroute);

  final CloudHttp _http;

  /// Pedido comum: vai e volta em JSON.
  Future<Map<String, dynamic>> _call(String path, [Map<String, Object?>? json]) async =>
      _http.read(await _http.send('POST', Uri.https(_api, path), json: json));

  /// Pedido com arquivo: os argumentos vão no cabeçalho e os bytes, no corpo.
  Future<HttpClientResponse> _bytes(
    String path,
    Map<String, Object?> arg, {
    Map<String, String> headers = const {},
    Uint8List? bytes,
  }) => _http.send(
    'POST',
    Uri.https(_content, path),
    headers: {...headers, 'Dropbox-API-Arg': dropboxApiArg(arg)},
    type: ContentType('application', 'octet-stream'),
    bytes: bytes,
    path: arg['path'] as String?,
  );

  /// E-mail da conta conectada (nome do servidor salvo).
  Future<String> email() async => (await _call('/2/users/get_current_account'))['email'] as String? ?? '';

  @override
  Future<List<RemoteEntry>> list(String path) async {
    final out = <RemoteEntry>[];
    var j = await _call('/2/files/list_folder', {'path': dropboxApiPath(path), 'limit': 2000});
    while (true) {
      for (final e in (j['entries'] as List).cast<Map<String, dynamic>>()) {
        if (dropboxEntry(e, path) case final entry?) out.add(entry);
      }
      if (j['has_more'] != true) return sortedEntries(out);
      j = await _call('/2/files/list_folder/continue', {'cursor': j['cursor']});
    }
  }

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) => saveRemote(
    entry,
    localDir,
    resume: resume,
    onBytes: onBytes,
    open: (offset) async =>
        rangeStart(await _bytes('/2/files/download', {'path': entry.path}, headers: rangeHeader(offset)), offset),
  );

  @override
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end) async =>
      partialBody(await _bytes('/2/files/download', {'path': entry.path}, headers: rangeOf(start, end)), start);

  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) async {
    final commit = {
      'path': remoteJoin(remoteDir, name ?? baseName(localFile)),
      'mode': 'overwrite',
      'autorename': false,
      'mute': true,
    };
    String? session;
    // Um pedaço só vai direto; o resto, por sessão. Nada fica inteiro na memória.
    await uploadInPieces(localFile, 8 << 20, onBytes, (piece, offset, total) async {
      final last = offset + piece.length >= total;
      final cursor = {'session_id': session, 'offset': offset};
      final res = await switch ((session, last)) {
        (null, true) => _bytes('/2/files/upload', commit, bytes: piece),
        (null, false) => _bytes('/2/files/upload_session/start', {'close': false}, bytes: piece),
        (_, false) => _bytes('/2/files/upload_session/append_v2', {'cursor': cursor, 'close': false}, bytes: piece),
        (_, true) => _bytes('/2/files/upload_session/finish', {'cursor': cursor, 'commit': commit}, bytes: piece),
      };
      if (session == null && !last) {
        session = (await _http.read(res))['session_id'] as String;
      } else {
        await res.drain<void>();
      }
    });
  }

  @override
  Future<void> mkdir(String path) => _call('/2/files/create_folder_v2', {'path': path, 'autorename': false});

  /// Vai para os excluídos do Dropbox (recuperável), como o próprio app do Dropbox faz.
  @override
  Future<void> delete(RemoteEntry entry) => _call('/2/files/delete_v2', {'path': entry.path});

  @override
  Future<void> rename(RemoteEntry entry, String newName) => _call('/2/files/move_v2', {
    'from_path': entry.path,
    'to_path': remoteJoin(remoteParent(entry.path), newName),
    'autorename': false,
  });

  @override
  Future<void> close() async => _http.close();
}
