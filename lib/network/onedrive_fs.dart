import 'dart:io';

import '../core/fs.dart';
import 'cloud_http.dart';
import 'google_auth.dart' show TokenSource;
import 'remote_fs.dart';
import 'remote_stream.dart';
import 'sftp_webdav.dart' show rangeHeader, rangeStart;

// OneDrive (Microsoft Graph) no mesmo formato dos outros servidores: caminhos "/Pasta/arquivo". Vale para contas
// pessoais e de trabalho ou escola.

const _root = 'https://graph.microsoft.com/v1.0/me/drive/root';

/// Endereço de [path] no Graph, com [action] ("children", "content"…) no fim.
Uri oneDriveUri(String path, [String action = '', Map<String, String>? query]) {
  final parts = [
    for (final p in path.split('/'))
      if (p.isNotEmpty) Uri.encodeComponent(p),
  ];
  final item = parts.isEmpty ? _root : '$_root:/${parts.join('/')}${action.isEmpty ? '' : ':'}';
  final uri = Uri.parse(action.isEmpty ? item : '$item/$action');
  return query == null ? uri : uri.replace(queryParameters: query);
}

/// Item da listagem de [folder]; null para o que não é arquivo nem pasta (blocos do OneNote, atalhos).
RemoteEntry? oneDriveEntry(Map<String, dynamic> j, String folder) {
  final name = j['name'] as String? ?? '', isDir = j['folder'] != null;
  if (name.isEmpty || (!isDir && j['file'] == null) || j['remoteItem'] != null) return null;
  return RemoteEntry(
    path: remoteJoin(folder, name),
    isDir: isDir,
    size: isDir ? 0 : (j['size'] as num?)?.toInt() ?? 0,
    modified: DateTime.tryParse(j['lastModifiedDateTime'] as String? ?? ''),
  );
}

class OneDriveFs implements RemoteFs, RangeReader {
  OneDriveFs(TokenSource token, {Uri Function(Uri uri)? reroute})
    : _http = CloudHttp('OneDrive', token, (j) => (j['error'] as Map?)?['message'] as String?, reroute: reroute);

  final CloudHttp _http;
  final _links = <String, (Uri, DateTime)>{}; // de onde baixar cada arquivo; vale cerca de uma hora
  static const _linkLife = Duration(minutes: 20);

  /// Pedaço do envio: o Graph exige múltiplos de 320 KiB.
  static const _piece = 32 * 320 * 1024;

  /// E-mail da conta conectada (nome do servidor salvo).
  Future<String> email() async {
    final j = await _http.read(
      await _http.send('GET', Uri.parse('https://graph.microsoft.com/v1.0/me?\$select=mail,userPrincipalName')),
    );
    return j['mail'] as String? ?? j['userPrincipalName'] as String? ?? '';
  }

  @override
  Future<List<RemoteEntry>> list(String path) async {
    final out = <RemoteEntry>[];
    Uri? page = oneDriveUri(path, 'children', {
      r'$top': '999',
      r'$select': 'name,size,file,folder,remoteItem,lastModifiedDateTime',
    });
    while (page != null) {
      final j = await _http.read(await _http.send('GET', page, path: path));
      for (final e in (j['value'] as List).cast<Map<String, dynamic>>()) {
        if (oneDriveEntry(e, path) case final entry?) out.add(entry);
      }
      final next = j['@odata.nextLink'] as String?;
      page = next == null ? null : Uri.parse(next);
      // O próximo pedido leva a chave da conta: só vai para o próprio Graph.
      if (page != null && (page.host != 'graph.microsoft.com' || !page.isScheme('https'))) page = null;
    }
    return sortedEntries(out);
  }

  /// O Graph não entrega os bytes: manda para outro endereço, que já traz a autorização e não pode receber o token.
  Future<HttpClientResponse> _open(String path, Map<String, String> headers) async {
    final known = _links[path];
    if (known != null && DateTime.now().difference(known.$2) < _linkLife) {
      try {
        return await _http.send('GET', known.$1, headers: headers, auth: false, path: path);
      } on FileSystemException {
        _links.remove(path); // venceu antes, ou o arquivo mudou
      }
    }
    final res = await _http.send('GET', oneDriveUri(path, 'content'), path: path);
    final to = Uri.tryParse(res.headers.value(HttpHeaders.locationHeader) ?? '');
    await res.drain<void>();
    if (to == null || !to.isScheme('https')) throw FileSystemException('OneDrive: HTTP ${res.statusCode}', path);
    _links[path] = (to, DateTime.now());
    return _http.send('GET', to, headers: headers, auth: false, path: path);
  }

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) => saveRemote(
    entry,
    localDir,
    resume: resume,
    onBytes: onBytes,
    open: (offset) async => rangeStart(await _open(entry.path, rangeHeader(offset)), offset),
  );

  @override
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end) async =>
      partialBody(await _open(entry.path, rangeOf(start, end)), start);

  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) async {
    final target = remoteJoin(remoteDir, name ?? baseName(localFile));
    _links.remove(target);
    Uri? session;
    await uploadInPieces(localFile, _piece, onBytes, (piece, offset, total) async {
      if (total <= 4000000) {
        final res = await _http.send(
          'PUT',
          oneDriveUri(target, 'content', const {'@microsoft.graph.conflictBehavior': 'replace'}),
          type: ContentType('application', 'octet-stream'),
          bytes: piece,
          path: target,
        );
        return res.drain<void>();
      }
      if (session == null) {
        final j = await _http.read(
          await _http.send(
            'POST',
            oneDriveUri(target, 'createUploadSession'),
            json: const {
              'item': {'@microsoft.graph.conflictBehavior': 'replace'},
            },
            path: target,
          ),
        );
        session = Uri.parse(j['uploadUrl'] as String);
      }
      final res = await _http.send(
        'PUT',
        session!,
        headers: {HttpHeaders.contentRangeHeader: 'bytes $offset-${offset + piece.length - 1}/$total'},
        bytes: piece,
        auth: false,
        path: target,
      );
      await res.drain<void>();
    });
  }

  @override
  Future<void> mkdir(String path) async {
    final res = await _http.send(
      'POST',
      oneDriveUri(remoteParent(path), 'children'),
      json: {'name': baseName(path), 'folder': const <String, Object>{}, '@microsoft.graph.conflictBehavior': 'fail'},
      path: path,
    );
    await res.drain<void>();
  }

  void _forget(String path) => _links.removeWhere((p, _) => p == path || p.startsWith('$path/'));

  /// Vai para a lixeira do OneDrive (recuperável), como o próprio app dele faz.
  @override
  Future<void> delete(RemoteEntry entry) async {
    await (await _http.send('DELETE', oneDriveUri(entry.path), path: entry.path)).drain<void>();
    _forget(entry.path);
  }

  @override
  Future<void> rename(RemoteEntry entry, String newName) async {
    final res = await _http.send(
      'PATCH',
      oneDriveUri(entry.path).replace(queryParameters: const {'@microsoft.graph.conflictBehavior': 'fail'}),
      json: {'name': newName},
      path: entry.path,
    );
    await res.drain<void>();
    _forget(entry.path);
    _links.remove(remoteJoin(remoteParent(entry.path), newName));
  }

  @override
  Future<void> close() async => _http.close();
}
