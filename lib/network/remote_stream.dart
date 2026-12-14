import 'dart:io';

import '../core/fs.dart';
import 'media_server.dart';
import 'net_util.dart';
import 'remote_fs.dart';

// Abrir vídeo, música e imagem da nuvem sem baixar: o player fala com este servidor, que só existe dentro do
// aparelho (127.0.0.1), e ele pede ao servidor remoto apenas o trecho que o player quer.

/// Servidores que entregam um trecho do meio do arquivo.
abstract interface class RangeReader {
  /// Bytes de [start] a [end], inclusive. Cancelar a leitura interrompe a transferência.
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end);
}

/// Corpo da resposta a [rangeOf]. Quem ignora o pedido e manda o arquivo inteiro só serve para ler do começo.
Stream<List<int>> partialBody(HttpClientResponse res, int start) {
  if (res.statusCode != HttpStatus.partialContent && start > 0) {
    res.listen(null).cancel();
    throw const HttpException('o servidor não aceita avançar no arquivo');
  }
  return res;
}

Map<String, String> rangeOf(int start, int end) => {HttpHeaders.rangeHeader: 'bytes=$start-$end'};

class RemoteStreamServer {
  RemoteStreamServer(this._fs);
  final RangeReader _fs;
  Future<HttpServer>? _server;
  final _files = <String, RemoteEntry>{}; // segredo do endereço -> arquivo

  Future<HttpServer> _start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(_handle, onError: (_) {});
    return server;
  }

  /// Endereço que só este aparelho alcança; o segredo impede outros apps dele de adivinhar.
  Future<String> publish(RemoteEntry entry) async {
    final server = await (_server ??= _start());
    final token = randomToken(32);
    _files[token] = entry;
    return Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: server.port,
      pathSegments: [token, baseName(entry.path)],
    ).toString();
  }

  Future<void> close() async {
    _files.clear();
    await (await _server)?.close(force: true);
    _server = null;
  }

  Future<void> _handle(HttpRequest req) async {
    final entry = _files[tokenOf(req)];
    if (entry == null) {
      req.response.statusCode = HttpStatus.notFound;
      return req.response.close().then<void>((_) {}, onError: (_) {});
    }
    await serveRange(
      req,
      size: entry.size,
      mime: MediaServer.mimeOf(entry.path),
      open: (start, end) => _fs.readRange(entry, start, end),
    );
  }
}

/// O servidor entrega um trecho do fim? Muitos vídeos têm o índice lá: sem isso o player não abre.
Future<bool> canSeek(String url, int size) async {
  final client = HttpClient();
  try {
    final req = await client.getUrl(Uri.parse(url));
    req.headers.set(HttpHeaders.rangeHeader, 'bytes=${size - 1}-${size - 1}');
    final res = await req.close();
    final got = await res.fold(0, (n, chunk) => n + chunk.length);
    return res.statusCode == HttpStatus.partialContent && got == 1;
  } on HttpException {
    return false;
  } finally {
    client.close(force: true);
  }
}
