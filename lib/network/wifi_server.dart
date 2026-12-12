import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:mime/mime.dart';

import '../core/format.dart';
import '../core/fs.dart';

/// Servidor HTTP na rede local para trocar arquivos com o PC pelo navegador.
/// Só responde dentro de `/token/` (token aleatório a cada início) e nunca fora de [root].
class WifiServer {
  WifiServer(this.root);

  final String root;
  HttpServer? _server;
  late final String token = _randomToken();
  String? address;

  bool get running => _server != null;
  String? get url => address == null || _server == null ? null : 'http://$address:${_server!.port}/$token/';

  static String _randomToken() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final r = Random.secure();
    return List.generate(8, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<void> start({int port = 8080}) async {
    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    } on SocketException {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, 0); // porta ocupada: escolhe outra
    }
    address = await localIp();
    _server!.listen(_handle, onError: (_) {});
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  static Future<String?> localIp() async {
    final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    final addrs = [for (final i in ifaces) ...i.addresses.where((a) => !a.isLoopback)];
    bool private(String ip) =>
        ip.startsWith('192.168.') || ip.startsWith('10.') || RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(ip);
    return (addrs.where((a) => private(a.address)).firstOrNull ?? addrs.firstOrNull)?.address;
  }

  /// Converte o caminho relativo da URL em absoluto; null se tentar sair da pasta compartilhada.
  String? resolve(String rel) {
    final parts = rel.split(RegExp(r'[\\/]')).where((p) => p.isNotEmpty).toList();
    if (parts.any((p) => p == '..' || p == '.' || p.contains(':'))) return null;
    final full = parts.fold(root, joinPath);
    if (!isWithin(root, full)) return null;
    // Um link/junção dentro da pasta poderia apontar para fora dela: compara os caminhos reais.
    if (FileSystemEntity.typeSync(full) != FileSystemEntityType.notFound) {
      try {
        final real = File(full).resolveSymbolicLinksSync();
        if (!isWithin(File(root).resolveSymbolicLinksSync(), real)) return null;
      } on FileSystemException {
        return null;
      }
    }
    return full;
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      final segs = req.uri.pathSegments;
      if (segs.isEmpty || segs.first != token) {
        res.statusCode = HttpStatus.notFound;
        return;
      }
      final action = segs.length > 1 ? segs[1] : '';
      final rel = req.uri.queryParameters['p'] ?? '';
      final path = resolve(rel);
      if (path == null) {
        res.statusCode = HttpStatus.forbidden;
        return;
      }
      if (req.method == 'POST' && action == 'upload') {
        await _upload(req, path);
        res.redirect(Uri.parse('/$token/?p=${Uri.encodeQueryComponent(rel)}'), status: HttpStatus.seeOther);
      } else if (action == 'dl') {
        await _download(res, path);
      } else {
        await _page(res, path, rel);
      }
    } on Object {
      // Mensagem genérica (sem caminhos do aparelho). Se a resposta já começou, só encerra.
      try {
        res.statusCode = HttpStatus.internalServerError;
        res.write('Erro ao processar o pedido.');
      } on StateError {
        // Cabeçalhos já enviados (ex.: cliente desconectou no meio do download).
      }
    } finally {
      await res.close().catchError((_) {});
    }
  }

  Future<void> _download(HttpResponse res, String path) async {
    final f = File(path);
    if (!await f.exists()) {
      res.statusCode = HttpStatus.notFound;
      return;
    }
    res.headers
      ..contentType = ContentType.binary
      ..contentLength = await f.length()
      ..set('Content-Disposition', "attachment; filename*=UTF-8''${Uri.encodeComponent(baseName(path))}");
    await res.addStream(f.openRead());
  }

  Future<void> _upload(HttpRequest req, String dir) async {
    final boundary = req.headers.contentType?.parameters['boundary'];
    if (boundary == null) throw const FormatException('Envio inválido');
    await for (final part in req.cast<List<int>>().transform(MimeMultipartTransformer(boundary))) {
      final disposition = HeaderValue.parse(part.headers['content-disposition'] ?? '');
      final raw = disposition.parameters['filename'];
      if (raw == null || raw.isEmpty) {
        await part.drain<void>();
        continue;
      }
      final name = baseName(raw); // navegadores antigos mandam o caminho completo
      if (validateName(name) != null) {
        await part.drain<void>();
        continue;
      }
      final target = await uniquePath(dir, name);
      final out = File(target).openWrite();
      try {
        await out.addStream(part);
        await out.close();
      } on Object {
        await out.close().catchError((_) {});
        await File(target).delete().catchError((_) => File(target)); // envio interrompido
        rethrow;
      }
    }
  }

  Future<void> _page(HttpResponse res, String dir, String rel) async {
    final esc = const HtmlEscape();
    final entries = sortEntries(await listDirectory(dir), SortBy.name);
    String link(String action, String childRel) => '/$token/$action?p=${Uri.encodeQueryComponent(childRel)}';
    final rows = StringBuffer();
    if (rel.isNotEmpty) {
      final up = rel.contains('/') ? rel.substring(0, rel.lastIndexOf('/')) : '';
      rows.write('<a class="row" href="${link('', up)}"><span class="ic">⬑</span><b>..</b></a>');
    }
    for (final e in entries) {
      final childRel = rel.isEmpty ? e.name : '$rel/${e.name}';
      final href = e.isDir ? link('', childRel) : link('dl', childRel);
      final meta = e.isDir ? 'Pasta' : '${formatBytes(e.size)} • ${formatDate(e.modified)}';
      rows.write(
        '<a class="row" href="$href"><span class="ic">${e.isDir ? '📁' : '📄'}</span>'
        '<span class="nm">${esc.convert(e.name)}</span><span class="mt">$meta</span></a>',
      );
    }
    res.headers.contentType = ContentType.html;
    res.write('''<!doctype html><html lang="pt-br"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>Nexa Files</title><style>
:root{color-scheme:light dark;--bg:#f5f7fb;--card:#fff;--tx:#18202e;--mu:#667085;--ac:#3d5afe;--ln:#e4e8f0}
@media(prefers-color-scheme:dark){:root{--bg:#0d1220;--card:#151c2e;--tx:#e8eef7;--mu:#8b9ab3;--ln:#232c42}}
body{margin:0;font:15px system-ui,Segoe UI,Roboto,sans-serif;background:var(--bg);color:var(--tx)}
main{max-width:860px;margin:auto;padding:20px 16px}h1{font-size:22px;margin:0 0 4px}
.path{color:var(--mu);margin-bottom:16px;overflow-wrap:anywhere}.card{background:var(--card);border:1px solid var(--ln);border-radius:16px;overflow:hidden}
.row{display:flex;gap:12px;align-items:center;padding:12px 16px;border-bottom:1px solid var(--ln);color:inherit;text-decoration:none}
.row:hover{background:color-mix(in srgb,var(--ac) 8%,transparent)}.nm{flex:1;overflow-wrap:anywhere}.mt{color:var(--mu);font-size:13px;white-space:nowrap}
form{display:flex;gap:10px;flex-wrap:wrap;margin:0 0 16px}button{background:var(--ac);color:#fff;border:0;border-radius:999px;padding:10px 18px;font-weight:600}
</style></head><body><main><h1>Nexa Files</h1><div class="path">/${esc.convert(rel)}</div>
<form method="post" enctype="multipart/form-data" action="${link('upload', rel)}">
<input type="file" name="f" multiple required><button>Enviar para esta pasta</button></form>
<div class="card">$rows</div></main></body></html>''');
  }
}
