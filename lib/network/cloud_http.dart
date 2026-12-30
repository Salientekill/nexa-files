import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../core/fs.dart';
import 'google_auth.dart' show TokenSource;
import 'remote_fs.dart';

/// Pedidos às nuvens com login: renova o token vencido e espera quando o serviço pede calma.
class CloudHttp {
  CloudHttp(this.name, this._token, this._message, {this.reroute});

  final String name;
  final TokenSource _token;

  /// A mensagem dentro do corpo de erro, que muda de serviço para serviço.
  final String? Function(Map<String, dynamic> body) _message;

  /// Nos testes, manda tudo para um servidor local.
  final Uri Function(Uri uri)? reroute;

  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);

  static const _patience = 4, _mostWait = Duration(seconds: 60);

  /// [auth] falso: endereço que já traz a própria autorização (e o token não pode ir para ele). Redirecionamento não é
  /// seguido: volta para quem chamou.
  Future<HttpClientResponse> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    Object? json,
    Uint8List? bytes,
    ContentType? type,
    bool auth = true,
    String? path,
  }) async {
    String? stale;
    var waits = 0;
    while (true) {
      final token = auth ? await _token(stale: stale) : null;
      final req = await _client.openUrl(method, reroute?.call(uri) ?? uri);
      req.followRedirects = false;
      if (token != null) req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      headers.forEach(req.headers.set);
      final body = json == null ? bytes : utf8.encode(jsonEncode(json));
      if (json != null) req.headers.contentType = ContentType.json;
      if (type != null) req.headers.contentType = type;
      if (body != null) {
        req.contentLength = body.length;
        req.add(body);
      } else if (method != 'GET') {
        req.contentLength = 0;
      }
      final res = await req.close();
      if (res.statusCode == HttpStatus.unauthorized && token != null && stale == null) {
        await res.drain<void>();
        stale = token; // vencido: renova e tenta uma vez
        continue;
      }
      if (const {429, 503}.contains(res.statusCode) && waits < _patience) {
        final asked = int.tryParse(res.headers.value(HttpHeaders.retryAfterHeader) ?? '');
        final wait = asked == null ? Duration(seconds: 1 << waits) : Duration(seconds: asked);
        if (wait <= _mostWait) {
          waits++;
          await res.drain<void>();
          await Future<void>.delayed(wait);
          continue;
        }
      }
      if (res.statusCode >= 400) throw await _error(res, path ?? uri.path);
      return res;
    }
  }

  Future<FileSystemException> _error(HttpClientResponse res, String path) async {
    final text = await utf8.decoder.bind(res).join();
    String? msg;
    try {
      msg = _message(jsonDecode(text) as Map<String, dynamic>);
    } on Object {
      // corpo não JSON
    }
    return FileSystemException('$name: ${msg ?? 'HTTP ${res.statusCode}'}', path);
  }

  Future<Map<String, dynamic>> read(HttpClientResponse res) async =>
      jsonDecode(await utf8.decoder.bind(res).join()) as Map<String, dynamic>;

  void close() => _client.close(force: true);
}

/// Lê [localFile] em pedaços de [size] e entrega cada um a [put], que diz se é o último. Um pedaço recusado por
/// excesso de pedidos vai de novo; por isso os bytes só contam depois de aceitos.
Future<void> uploadInPieces(
  String localFile,
  int size,
  OnBytes? onBytes,
  Future<void> Function(Uint8List piece, int offset, int total) put,
) async {
  final raf = await File(localFile).open();
  try {
    final total = await raf.length();
    var offset = 0;
    do {
      final piece = await raf.read(size);
      if (piece.isEmpty && offset < total) throw FileSystemException('EOF', localFile); // encolheu no meio do envio
      await put(piece, offset, total);
      offset += piece.length;
      onBytes?.call(piece.length);
    } while (offset < total);
  } finally {
    await raf.close();
  }
}

/// Pastas primeiro, por nome, como nos outros servidores.
List<RemoteEntry> sortedEntries(List<RemoteEntry> all) =>
    all..sort((a, b) => a.isDir != b.isDir ? (a.isDir ? -1 : 1) : a.name.toLowerCase().compareTo(b.name.toLowerCase()));
