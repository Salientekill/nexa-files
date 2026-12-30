import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:mime/mime.dart';

import '../core/fs.dart';
import 'net_util.dart';

// Servidor HTTP mínimo para a TV buscar o arquivo transmitido. Só serve os arquivos publicados
// (endereço com token aleatório), com suporte a Range para a TV poder avançar e voltar.

class MediaServer {
  HttpServer? _server;
  String? _ip;
  final _files = <String, String>{}; // token -> caminho
  final _texts = <String, Uint8List>{}; // token -> legenda
  final _captions = <String, String>{}; // token do vídeo -> endereço da legenda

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

  /// Publica [srt] como a legenda do vídeo já publicado em [video] e devolve o endereço dela.
  Future<String> publishSubtitle(String srt, String video) async {
    final token = randomToken(16), uri = Uri.parse(video);
    _texts[token] = Uint8List.fromList(utf8.encode(srt));
    // Com o nome do vídeo: há TVs que procuram "filme.srt" ao lado de "filme.mp4".
    final name = uri.pathSegments.last, dot = name.lastIndexOf('.');
    final url =
        'http://${uri.authority}/$token/${Uri.encodeComponent('${dot > 0 ? name.substring(0, dot) : name}.srt')}';
    _captions[uri.pathSegments.first] = url;
    return url;
  }

  Future<void> close() async {
    _files.clear();
    _texts.clear();
    _captions.clear();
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
    final token = tokenOf(req);
    if (_texts[token] case final text?) {
      return serveRange(
        req,
        size: text.length,
        mime: 'text/srt; charset=utf-8',
        open: (start, end) async => Stream.value(Uint8List.sublistView(text, start, end + 1)),
      );
    }
    final path = _files[token];
    if (path == null) {
      req.response.statusCode = HttpStatus.notFound;
      return req.response.close().then<void>((_) {}, onError: (_) {});
    }
    final file = File(path);
    // Cabeçalhos DLNA: algumas TVs recusam o arquivo sem eles.
    req.response.headers
      ..set('transferMode.dlna.org', 'Streaming')
      ..set('contentFeatures.dlna.org', 'DLNA.ORG_OP=01;DLNA.ORG_CI=0;DLNA.ORG_FLAGS=01700000000000000000000000000000');
    // As da Samsung procuram a legenda aqui.
    if (_captions[token] case final url?) req.response.headers.set('CaptionInfo.sec', url);
    await serveRange(
      req,
      size: await file.length().catchError((_) => 0),
      mime: mimeOf(path),
      open: (start, end) async => file.openRead(start, end + 1),
    );
  }
}

/// Segredo no começo do endereço, ou null se ele vier malformado ("/%FF"): decodificar lança erro.
String? tokenOf(HttpRequest req) {
  try {
    return req.uri.pathSegments.firstOrNull;
  } on Object {
    return null;
  }
}

/// Responde a um pedido de mídia, inteiro ou em trecho (Range). [open] lê de start a end, inclusive.
Future<void> serveRange(
  HttpRequest req, {
  required int size,
  required String mime,
  required Future<Stream<List<int>>> Function(int start, int end) open,
}) async {
  final res = req.response;
  try {
    if (req.method != 'GET' && req.method != 'HEAD') {
      res.statusCode = HttpStatus.notFound;
      return;
    }
    res.headers
      ..contentType = ContentType.parse(mime)
      ..set('accept-ranges', 'bytes');
    final range = MediaServer.parseRange(req.headers.value('range'), size);
    if (req.headers.value('range') != null && range == null) {
      res.statusCode = HttpStatus.requestedRangeNotSatisfiable;
      res.headers.set('content-range', 'bytes */$size');
      return;
    }
    final (start, end) = range ?? (0, size - 1);
    // Antes dos cabeçalhos: se a leitura nem começar, ainda dá para responder com erro.
    final body = req.method == 'GET' && size > 0 ? await open(start, end) : null;
    if (range != null) {
      res.statusCode = HttpStatus.partialContent;
      res.headers.set('content-range', 'bytes $start-$end/$size');
    }
    res.contentLength = size == 0 ? 0 : end - start + 1;
    if (body != null) await res.addStream(body);
  } on Object {
    // Quem assiste costuma fechar a conexão ao avançar; com os cabeçalhos já enviados não dá para mudar o status.
    try {
      res.statusCode = HttpStatus.internalServerError;
      res.contentLength = 0;
    } on Object {
      // resposta já começou
    }
  } finally {
    await res.close().catchError((_) {});
  }
}
