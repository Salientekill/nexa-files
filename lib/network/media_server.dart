import 'dart:io';
import 'dart:math';

import 'package:mime/mime.dart';

import '../core/fs.dart';
import 'net_util.dart';

// Servidor HTTP mínimo para a TV buscar o arquivo transmitido. Só serve os arquivos publicados
// (endereço com token aleatório), com suporte a Range para a TV poder avançar e voltar.

class MediaServer {
  HttpServer? _server;
  String? _ip;
  final _files = <String, String>{}; // token -> caminho

  Future<void> _ensure() async {
    if (_server != null) return;
    _server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _ip = await localIp();
    _server!.listen(_handle, onError: (_) {});
  }

  /// Publica [path] e devolve o endereço que a TV vai abrir.
  Future<String> publish(String path, {String? host}) async {
    await _ensure();
    final token = randomToken(16);
    _files[token] = path;
    final name = Uri.encodeComponent(baseName(path));
    return 'http://${host ?? _ip ?? '127.0.0.1'}:${_server!.port}/$token/$name';
  }

  Future<void> close() async {
    _files.clear();
    await _server?.close(force: true);
    _server = null;
  }

  static String mimeOf(String path) => lookupMimeType(path) ?? 'application/octet-stream';

  /// "bytes=500-" / "bytes=0-99" -> (início, fim inclusivo), ou null se inválido.
  static (int, int)? parseRange(String? header, int size) {
    if (header == null) return null;
    final m = RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(header.trim());
    if (m == null || size == 0) return null;
    final a = m.group(1)!, b = m.group(2)!;
    if (a.isEmpty && b.isEmpty) return null;
    if (a.isEmpty) {
      final n = int.parse(b); // últimos n bytes
      return n <= 0 ? null : (max(0, size - n), size - 1);
    }
    final start = int.parse(a);
    final end = b.isEmpty ? size - 1 : min(int.parse(b), size - 1);
    return start > end || start >= size ? null : (start, end);
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      final segs = req.uri.pathSegments;
      final path = segs.isEmpty ? null : _files[segs.first];
      if (path == null || (req.method != 'GET' && req.method != 'HEAD')) {
        res.statusCode = HttpStatus.notFound;
        return;
      }
      final file = File(path);
      final size = await file.length();
      res.headers
        ..contentType = ContentType.parse(mimeOf(path))
        ..set('accept-ranges', 'bytes')
        // Cabeçalhos DLNA: algumas TVs recusam o arquivo sem eles.
        ..set('transferMode.dlna.org', 'Streaming')
        ..set(
          'contentFeatures.dlna.org',
          'DLNA.ORG_OP=01;DLNA.ORG_CI=0;DLNA.ORG_FLAGS=01700000000000000000000000000000',
        );
      final range = parseRange(req.headers.value('range'), size);
      if (req.headers.value('range') != null && range == null) {
        res.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        res.headers.set('content-range', 'bytes */$size');
        return;
      }
      final (start, end) = range ?? (0, size - 1);
      if (range != null) {
        res.statusCode = HttpStatus.partialContent;
        res.headers.set('content-range', 'bytes $start-$end/$size');
      }
      res.contentLength = size == 0 ? 0 : end - start + 1;
      if (req.method == 'GET' && size > 0) await res.addStream(file.openRead(start, end + 1));
    } on Object {
      // A TV costuma fechar a conexão ao avançar; com os cabeçalhos já enviados não dá para mudar o status.
      try {
        res.statusCode = HttpStatus.internalServerError;
      } on StateError {
        // resposta já começou
      }
    } finally {
      await res.close().catchError((_) {});
    }
  }
}
