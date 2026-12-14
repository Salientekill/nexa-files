import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../l10n/l10n.dart';
import 'ftp_server.dart';
import 'nearby_share.dart';

// "Conectar a um aparelho": quem tem o Nexa aberto aparece na busca do outro. O toque vira um pedido na tela
// do dono; se ele permitir, um servidor FTP só para aquele aparelho abre a pasta, com senha nova a cada vez.

const linkDiscoveryPort = 45455;
const linkProbe = 'NEXA-LINK?';
const _askTimeout = Duration(seconds: 60);

class LinkRequest {
  const LinkRequest(this.name, this.host, [this.port]);
  final String name, host;
  final int? port; // onde quem pediu também recebe pedidos; null = ele não aparece para os outros

  /// Para pedir acesso de volta, na mesma conexão.
  NearbyPeer? get peer => port == null ? null : NearbyPeer(name, host, port!);
}

/// O que o dono liberou: a pasta e se o outro lado pode alterar.
class LinkPermit {
  const LinkPermit(this.root, {required this.canWrite});
  final String root;
  final bool canWrite;
}

/// Acesso recebido do outro aparelho.
class LinkAccess {
  const LinkAccess(this.port, this.password);
  final int port;
  final String password;
}

/// Lado que mostra os arquivos.
class LinkHost {
  LinkHost({required this.name, required this.ask, this.onChanged});

  String name; // pode mudar com a busca ligada

  /// Pergunta ao dono; null = recusado. [expired] completa quando o pedido perde a validade.
  final Future<LinkPermit?> Function(LinkRequest request, Future<void> expired) ask;
  final void Function()? onChanged;

  HttpServer? _http;
  RawDatagramSocket? _udp;
  final _guests = <String, (LinkRequest, FtpServer)>{}; // por endereço de rede
  bool _asking = false;
  final _refused = <String, DateTime>{};

  /// Quem está com acesso agora.
  List<LinkRequest> get guests => [for (final (request, _) in _guests.values) request];

  int? get port => _http?.port;

  Future<void> start({int udpPort = linkDiscoveryPort}) async {
    _http = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _http!.listen(_handle, onError: (_) {});
    try {
      _udp = await answerProbes(linkProbe, () => name, _http!.port, udpPort: udpPort);
    } on Object {
      await hide();
      rethrow;
    }
  }

  /// Some da busca; quem já tem acesso continua.
  Future<void> hide() async {
    _udp?.close();
    _udp = null;
    await _http?.close(force: true);
    _http = null;
  }

  /// Corta o acesso de [guest], ou de todos.
  Future<void> stopSharing([LinkRequest? guest]) async {
    final ended = [
      for (final e in [..._guests.entries])
        if (guest == null || e.key == guest.host) _guests.remove(e.key)!.$2,
    ];
    await Future.wait(ended.map((ftp) => ftp.stop()));
    onChanged?.call();
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      if (req.method == 'POST' && req.uri.path == '/link') {
        await _link(req);
      } else {
        res.statusCode = HttpStatus.notFound;
      }
    } on Object {
      try {
        res.statusCode = HttpStatus.badRequest;
      } on StateError {
        // resposta já começou
      }
    }
    await res.close().catchError((_) {});
  }

  Future<void> _link(HttpRequest req) async {
    final res = req.response;
    final host = req.connectionInfo!.remoteAddress.address;
    final bytes = <int>[];
    await for (final chunk in req.timeout(const Duration(seconds: 10))) {
      bytes.addAll(chunk);
      if (bytes.length > 4096) throw const FormatException('pedido grande demais');
    }
    final j = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    // Recusado há pouco: não deixa encher a tela de pedidos.
    final refusedAt = _refused[host];
    if (refusedAt != null && DateTime.now().difference(refusedAt) < const Duration(seconds: 20)) {
      res.statusCode = HttpStatus.forbidden;
      return;
    }
    if (_asking) {
      res.statusCode = HttpStatus.conflict;
      return;
    }
    _asking = true;
    final back = j['port'];
    final request = LinkRequest(
      cleanPeerName(j['name'] as String?),
      host,
      back is int && back > 0 && back < 65536 ? back : null,
    );
    final expired = Completer<void>();
    final timer = Timer(_askTimeout, expired.complete);
    final LinkPermit? permit;
    try {
      permit = await Future.any([ask(request, expired.future), expired.future.then((_) => null)]);
    } finally {
      timer.cancel();
      _asking = false;
    }
    if (permit == null) {
      _refused[host] = DateTime.now();
      res.statusCode = HttpStatus.forbidden;
      return;
    }
    await _guests.remove(host)?.$2.stop(); // o mesmo aparelho pediu de novo; os outros seguem
    final ftp = FtpServer(permit.root, readOnly: !permit.canWrite, onlyFrom: host);
    await ftp.start();
    _guests[host] = (request, ftp);
    onChanged?.call();
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode({'port': ftp.port, 'password': ftp.password}));
  }
}

/// Pede acesso a [peer] e espera a resposta do dono. Fechar [client] cancela.
/// [myPort]: porta em que este aparelho recebe pedidos, para o outro poder pedir de volta.
Future<LinkAccess> requestAccess(
  NearbyPeer peer, {
  required String myName,
  required HttpClient client,
  int? myPort,
}) async {
  client.connectionTimeout = const Duration(seconds: 8);
  final req = await client.postUrl(Uri(scheme: 'http', host: peer.host, port: peer.port, path: '/link'));
  req.headers.contentType = ContentType.json;
  req.write(jsonEncode({'name': myName, 'port': ?myPort}));
  final res = await req.close().timeout(_askTimeout + const Duration(seconds: 15));
  final body = await utf8.decoder.bind(res).join();
  if (res.statusCode == HttpStatus.forbidden) throw NearbyRejected(currentL10n.linkDenied(peer.name));
  if (res.statusCode == HttpStatus.conflict) throw NearbyRejected(currentL10n.linkBusy(peer.name));
  if (res.statusCode != HttpStatus.ok) {
    throw NearbyRejected(currentL10n.networkNearbyFailedCode('${res.statusCode}'));
  }
  final j = jsonDecode(body) as Map<String, dynamic>;
  return LinkAccess((j['port'] as num).toInt(), j['password'] as String);
}
