import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:pinenacl/x25519.dart' show SecretBox;

import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'nearby_crypto.dart';
import 'net_util.dart';
import 'remote_fs.dart' show partSuffix;

// "Remetente" (como no ES): envia arquivos para outro aparelho com o Nexa na mesma rede Wi-Fi
// (celular ↔ celular ou celular ↔ PC). Descoberta por broadcast UDP; transferência por HTTP, com oferta e
// arquivos cifrados de ponta a ponta (nearby_crypto.dart). As duas telas mostram o mesmo código de confirmação:
// quem envia confere antes de mandar a lista de arquivos; quem recebe confere ao aceitar a oferta.

const nearbyDiscoveryPort = 45454;
const _probe = 'NEXA-NEARBY?';
const _maxFiles = 20000;
const _handshakeTtl = Duration(minutes: 5);

class NearbyPeer {
  const NearbyPeer(this.name, this.host, this.port, {this.desktop = false});
  final String name, host;
  final int port;
  final bool desktop; // para o ícone

  @override
  bool operator ==(Object other) => other is NearbyPeer && other.host == host && other.port == port;

  @override
  int get hashCode => Object.hash(host, port);
}

class NearbyFile {
  const NearbyFile(this.name, this.size);
  final String name; // caminho relativo com "/" (pastas enviadas mantêm a estrutura)
  final int size;
}

class NearbyOffer {
  const NearbyOffer(this.sender, this.host, this.files, {this.code = ''});
  final String sender;
  final String code; // código de confirmação: igual ao da tela de quem envia = ninguém no meio
  final String host; // de onde a conexão veio de fato; o nome é só o que o outro lado diz
  String get from => '$sender ($host)';
  final List<NearbyFile> files;
  int get totalSize => files.fold(0, (s, f) => s + f.size);
}

/// Nome relativo seguro vindo da rede: sem "..", sem caminho absoluto, sem unidade, sem controle.
bool isSafeRelativeName(String name) {
  if (name.isEmpty || name.length > 1024 || name.startsWith('/') || name.contains(r'\') || name.contains(':')) {
    return false;
  }
  if (RegExp(r'[\x00-\x1f]').hasMatch(name)) return false;
  return name
      .split('/')
      // No Windows, "NUL.txt" some sem erro ao gravar: melhor recusar do que dizer que chegou.
      .every((s) => s.isNotEmpty && s != '.' && s != '..' && (!Platform.isWindows || validateName(s) == null));
}

/// Nome vindo da rede, para mostrar na tela: curto, sem controle nem caracteres invisíveis. Qualquer aparelho pode
/// copiar um nome: quem mostra o nome mostra sempre o endereço junto.
String cleanPeerName(String? raw) {
  final name = (raw ?? currentL10n.networkNearbyDefaultSender)
      .replaceAll(RegExp(r'[\p{C}\p{Z}]+', unicode: true), ' ')
      .trim();
  return name.length > 60 ? name.substring(0, 60) : name;
}

/// Responde a quem procurar por [probe] com o nome e a porta HTTP deste aparelho.
Future<RawDatagramSocket> answerProbes(
  String probe,
  String Function() name,
  int httpPort, {
  required int udpPort,
}) async {
  final udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, udpPort, reuseAddress: true);
  udp.listen((event) {
    if (event != RawSocketEvent.read) return;
    final d = udp.receive();
    if (d == null || utf8.decode(d.data, allowMalformed: true) != probe) return;
    udp.send(utf8.encode(jsonEncode({'name': name(), 'port': httpPort, 'pc': !Platform.isAndroid})), d.address, d.port);
  }, onError: (_) {});
  return udp;
}

class _Handshake {
  _Handshake(this.host, this.commitment);
  final String host;
  final List<int> commitment;
  final keys = NearbyKeys.generate();
  final at = DateTime.now();
  ({SecretBox box, String code})? session; // depois de /key
}

class _Session {
  _Session(this.id, this.offer, this.box) : pending = {for (var i = 0; i < offer.files.length; i++) i};
  final String id;
  final NearbyOffer offer;
  final SecretBox box;
  final Set<int> pending; // índices em offer.files ainda não recebidos
  final saved = <String>[];
  int received = 0;
  DateTime lastActivity = DateTime.now();
}

/// Lado que recebe: anuncia-se na rede e grava em [saveDir] o que o usuário aceitar.
class NearbyReceiver {
  NearbyReceiver({required this.name, required this.saveDir, required this.accept});

  final String name;
  final String saveDir;
  final Future<bool> Function(NearbyOffer offer) accept;
  void Function(int received, int total, String current)? onProgress;
  void Function(NearbyOffer offer, List<String> saved)? onDone;

  /// Código de uma troca de chaves que chegou em /key: mostrar já, pois quem envia confere antes de ofertar.
  void Function(String host, String code)? onCode;

  HttpServer? _http;
  RawDatagramSocket? _udp;
  _Session? _session;
  bool _asking = false;
  final _handshakes = <String, _Handshake>{};

  int? get port => _http?.port;

  Future<void> start({int udpPort = nearbyDiscoveryPort}) async {
    // resolveInside precisa da pasta existindo para conferir links simbólicos.
    await Directory(saveDir).create(recursive: true);
    await _clearLeftovers();
    _http = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _http!.listen(_handle, onError: (_) {});
    _udp = await answerProbes(_probe, () => name, _http!.port, udpPort: udpPort);
  }

  /// Pedaços de um recebimento em que o app foi fechado no meio.
  Future<void> _clearLeftovers() async {
    final old = DateTime.now().subtract(const Duration(hours: 1));
    try {
      await for (final f in Directory(saveDir).list(recursive: true, followLinks: false)) {
        if (f is File && f.path.endsWith(partSuffix) && (await f.lastModified()).isBefore(old)) await f.delete();
      }
    } on FileSystemException {
      // sem permissão ou apagado por fora: não impede de receber
    }
  }

  Future<void> stop() async {
    _udp?.close();
    _udp = null;
    await _http?.close(force: true);
    _http = null;
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      switch ((req.method, req.uri.path)) {
        case ('POST', '/hello'):
          await _hello(req);
        case ('POST', '/key'):
          await _key(req);
        case ('POST', '/offer'):
          await _offer(req);
        case ('PUT', '/file'):
          await _file(req);
        case ('POST', '/done'):
          await _done(req);
        default:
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

  bool get _busy {
    // Quem enviava sumiu no meio: libera para a próxima oferta.
    if (_session != null && DateTime.now().difference(_session!.lastActivity) > const Duration(minutes: 1)) {
      _session = null;
    }
    return _session != null || _asking;
  }

  static Future<List<int>> _readBody(HttpRequest req, int max) async {
    if (req.contentLength > max) throw const FormatException('pedido grande demais');
    // Lê com limite mesmo sem Content-Length: qualquer aparelho da rede pode mandar o pedido.
    final bytes = <int>[];
    await for (final chunk in req.timeout(const Duration(seconds: 15))) {
      bytes.addAll(chunk);
      if (bytes.length > max) throw const FormatException('pedido grande demais');
    }
    return bytes;
  }

  static String _host(HttpRequest req) => req.connectionInfo?.remoteAddress.address ?? '?';

  /// 1º passo: quem envia manda o compromisso com a sua chave e recebe a deste lado.
  Future<void> _hello(HttpRequest req) async {
    final res = req.response;
    if (_busy) {
      res.statusCode = HttpStatus.conflict;
      return;
    }
    final j = jsonDecode(utf8.decode(await _readBody(req, 4096))) as Map<String, dynamic>;
    if (j['v'] != nearbyProtocol) {
      res.statusCode = HttpStatus.upgradeRequired;
      return;
    }
    final commitment = base64.decode(j['commit'] as String);
    if (commitment.length != 32) throw const FormatException('compromisso inválido');
    final now = DateTime.now();
    final host = _host(req);
    // Uma troca pendente por endereço (a nova substitui a anterior): quem está no meio não junta várias tentativas
    // para multiplicar a chance de acertar o código. Prazo longo: quem envia ainda vai conferir o código na tela.
    _handshakes.removeWhere((_, h) => h.host == host || now.difference(h.at) > _handshakeTtl);
    if (_handshakes.length >= 16) _handshakes.remove(_handshakes.keys.first); // a mais antiga
    final id = randomToken(24);
    final h = _handshakes[id] = _Handshake(host, commitment);
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode({'v': nearbyProtocol, 'id': id, 'pk': base64.encode(h.keys.public)}));
  }

  _Handshake? _pending(HttpRequest req) {
    final id = req.uri.queryParameters['id'];
    final h = id == null ? null : _handshakes[id];
    if (h != null && h.host == _host(req) && DateTime.now().difference(h.at) <= _handshakeTtl) return h;
    // Sem /hello antes: remetente de versão antiga, que mandaria tudo em texto puro.
    req.response.statusCode = id == null ? HttpStatus.upgradeRequired : HttpStatus.forbidden;
    return null;
  }

  /// 2º passo: a chave de quem envia, conferida com o compromisso. Daqui sai o código das duas telas.
  Future<void> _key(HttpRequest req) async {
    final h = _pending(req);
    if (h == null || h.session != null) {
      if (h != null) req.response.statusCode = HttpStatus.forbidden; // só uma chave por troca
      return;
    }
    final j = jsonDecode(utf8.decode(await _readBody(req, 4096))) as Map<String, dynamic>;
    final theirs = base64.decode(j['pk'] as String);
    if (!_sameBytes(nearbyCommitment(theirs), h.commitment)) throw const FormatException('chave não confere');
    h.session = nearbySession(h.keys.agree(theirs), theirs, h.keys.public);
    onCode?.call(h.host, h.session!.code);
  }

  /// 3º passo (só depois que quem envia conferiu o código): a oferta cifrada.
  Future<void> _offer(HttpRequest req) async {
    final res = req.response;
    final h = _pending(req);
    if (h == null) return;
    final session = h.session;
    if (session == null) {
      res.statusCode = HttpStatus.forbidden;
      return;
    }
    if (_busy) {
      res.statusCode = HttpStatus.conflict; // já recebendo de alguém
      return;
    }
    final id = req.uri.queryParameters['id']!;
    _handshakes.remove(id); // uma oferta por troca de chaves
    final j = jsonDecode(utf8.decode(await _readBody(req, 8 * 1024 * 1024))) as Map<String, dynamic>;
    final o = jsonDecode(utf8.decode(openRecord(session.box, 0, 0, base64.decode(j['offer'] as String))));
    final files = [for (final f in o['files'] as List) NearbyFile(f['name'] as String, (f['size'] as num).toInt())];
    if (files.isEmpty || files.length > _maxFiles || files.any((f) => !isSafeRelativeName(f.name) || f.size < 0)) {
      throw const FormatException('oferta inválida');
    }
    final offer = NearbyOffer(cleanPeerName(o['sender'] as String?), h.host, files, code: session.code);
    _asking = true;
    final ok = await accept(offer).whenComplete(() => _asking = false);
    if (!ok) {
      res.statusCode = HttpStatus.forbidden;
      return;
    }
    _session = _Session(id, offer, session.box);
  }

  static bool _sameBytes(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// O id da sessão vai em texto puro; o conteúdo só abre com a chave. Ainda assim, só aceita do mesmo endereço
  /// que fez a oferta (o que o usuário viu e aprovou na tela).
  bool _fromOfferer(HttpRequest req, _Session s) => req.uri.queryParameters['id'] == s.id && _host(req) == s.offer.host;

  Future<void> _file(HttpRequest req) async {
    final s = _session;
    final index = int.tryParse(req.uri.queryParameters['i'] ?? '') ?? -1;
    if (s == null || !_fromOfferer(req, s) || !s.pending.contains(index)) {
      req.response.statusCode = HttpStatus.forbidden;
      return;
    }
    s.pending.remove(index);
    final NearbyFile(:name, size: declared) = s.offer.files[index];
    final target = resolveInside(saveDir, name);
    if (target == null) throw const FormatException('caminho inválido');
    await Directory(parentOf(target)).create(recursive: true);
    final out = await uniquePath(parentOf(target), baseName(target));
    final tmp = File('$out$partSuffix');
    final sink = tmp.openWrite();
    var got = 0;
    try {
      // addStream espera a gravação: rede rápida + cartão lento não junta o arquivo inteiro na RAM.
      await sink.addStream(
        openRecords(req, s.box, index + 1).map((chunk) {
          got += chunk.length;
          if (got > declared) throw const FormatException('arquivo maior que o anunciado');
          s.received += chunk.length;
          s.lastActivity = DateTime.now();
          onProgress?.call(s.received, s.offer.totalSize, name);
          return chunk;
        }),
      );
      await sink.close();
      if (got != declared) throw const FormatException('arquivo incompleto');
      await tmp.rename(out);
      s.saved.add(out);
    } on Object {
      await sink.close().catchError((_) {});
      if (await tmp.exists()) await tmp.delete();
      rethrow;
    }
  }

  Future<void> _done(HttpRequest req) async {
    final s = _session;
    if (s == null || !_fromOfferer(req, s)) {
      req.response.statusCode = HttpStatus.forbidden;
      return;
    }
    if (utf8.decode(openRecord(s.box, 0, 1, await _readBody(req, 1024))) != 'done') {
      throw const FormatException('fim inválido');
    }
    _session = null;
    onDone?.call(s.offer, s.saved);
  }
}

/// Procura aparelhos com o "Receber" aberto. [targets] permite testar sem broadcast.
Future<List<NearbyPeer>> discoverPeers({
  Duration timeout = const Duration(seconds: 2),
  List<InternetAddress>? targets,
  int port = nearbyDiscoveryPort,
  String probe = _probe,
}) async {
  final sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0)
    ..broadcastEnabled = true;
  final found = <NearbyPeer>{};
  // Este aparelho também responde: não aparece na própria lista (nos testes, [targets] é ele mesmo).
  final mine = targets != null ? const <String>{} : {for (final a in await localIPv4s()) a.address};
  sock.listen((event) {
    if (event != RawSocketEvent.read) return;
    final d = sock.receive();
    if (d == null) return;
    try {
      final j = jsonDecode(utf8.decode(d.data)) as Map<String, dynamic>;
      final name = cleanPeerName(j['name'] as String? ?? d.address.address);
      found.add(NearbyPeer(name, d.address.address, (j['port'] as num).toInt(), desktop: j['pc'] == true));
    } on Object {
      // resposta que não é do Nexa
    }
  }, onError: (_) {});
  try {
    final dests = targets ?? await _probeAddresses();
    final data = utf8.encode(probe);
    for (var i = 0; i < 3; i++) {
      for (final a in dests) {
        if (!mine.contains(a.address)) sock.send(data, a, port);
      }
      await Future<void>.delayed(timeout ~/ 3);
    }
  } finally {
    sock.close();
  }
  return [...found.where((p) => !mine.contains(p.host))];
}

/// O broadcast geral e o de cada rede /24; e, como muitos roteadores não repassam broadcast entre aparelhos do
/// Wi-Fi, também cada endereço da rede um a um.
Future<List<InternetAddress>> _probeAddresses() async {
  final out = <InternetAddress>[InternetAddress('255.255.255.255')];
  for (final a in await localIPv4s()) {
    final net = subnet24(a.address);
    out.add(InternetAddress('$net.255'));
    if (isPrivateIPv4(a.address)) out.addAll([for (var i = 1; i < 255; i++) InternetAddress('$net.$i')]);
  }
  return out;
}

/// Lista os arquivos a enviar: pastas entram com tudo dentro, mantendo "pasta/sub/arquivo".
Future<List<(String path, NearbyFile file)>> expandForSending(List<String> paths) async {
  final out = <(String, NearbyFile)>[];
  for (final p in paths) {
    final type = await FileSystemEntity.type(p, followLinks: false);
    if (type == FileSystemEntityType.file) {
      out.add((p, NearbyFile(baseName(p), await File(p).length())));
    } else if (type == FileSystemEntityType.directory) {
      final base = parentOf(p);
      await for (final e in Directory(p).list(recursive: true, followLinks: false)) {
        if (e is! File) continue;
        final rel = e.path.substring(base.length + 1).replaceAll(r'\', '/');
        out.add((e.path, NearbyFile(rel, await e.length())));
      }
    }
  }
  return out;
}

class NearbyRejected implements Exception {
  const NearbyRejected(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Envia [paths] para [peer]. Lança [NearbyRejected] se o outro lado recusar, estiver ocupado ou for antigo.
/// [confirmCode]: mostra o código de confirmação (o outro lado vê o mesmo) e diz se a pessoa conferiu. Só depois
/// disso a lista de arquivos sai daqui: quem se passar pelo outro aparelho não recebe nada. Devolve false se a
/// pessoa cancelou nessa hora.
Future<bool> sendToPeer(
  NearbyPeer peer,
  List<String> paths, {
  required String senderName,
  required Future<bool> Function(String code) confirmCode,
  void Function(int sent, int total, String current)? onProgress,
}) async {
  final items = await expandForSending(paths);
  if (items.isEmpty) throw NearbyRejected(currentL10n.networkNearbyNothingToSend);
  final total = items.fold<int>(0, (s, i) => s + i.$2.size);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  final base = Uri(scheme: 'http', host: peer.host, port: peer.port);
  void check(HttpClientResponse res) {
    switch (res.statusCode) {
      case HttpStatus.ok:
        return;
      case HttpStatus.forbidden:
        throw NearbyRejected(currentL10n.networkNearbyDeclined);
      case HttpStatus.conflict:
        throw NearbyRejected(currentL10n.networkNearbyBusy);
      case HttpStatus.notFound || HttpStatus.upgradeRequired:
        throw NearbyRejected(currentL10n.networkNearbyOutdated);
      default:
        throw NearbyRejected(currentL10n.networkNearbyFailedCode('${res.statusCode}'));
    }
  }

  try {
    final keys = NearbyKeys.generate();
    final helloReq = await client.postUrl(base.replace(path: '/hello'));
    helloReq.headers.contentType = ContentType.json;
    helloReq.write(jsonEncode({'v': nearbyProtocol, 'commit': base64.encode(keys.commitment)}));
    final helloRes = await helloReq.close().timeout(const Duration(seconds: 15));
    final helloBody = await utf8.decoder.bind(helloRes).join();
    check(helloRes);
    final hello = jsonDecode(helloBody) as Map<String, dynamic>;
    final id = hello['id'] as String;
    final theirs = base64.decode(hello['pk'] as String);
    final session = nearbySession(keys.agree(theirs), keys.public, theirs);
    final keyReq = await client.postUrl(base.replace(path: '/key', queryParameters: {'id': id}));
    keyReq.headers.contentType = ContentType.json;
    keyReq.write(jsonEncode({'pk': base64.encode(keys.public)}));
    final keyRes = await keyReq.close().timeout(const Duration(seconds: 15));
    await keyRes.drain<void>();
    check(keyRes);
    // Sem protocolo para avisar a desistência: a troca pendente expira sozinha do outro lado.
    if (!await confirmCode(session.code)) return false;

    final offer = utf8.encode(
      jsonEncode({
        'sender': senderName,
        'files': [
          for (final i in items) {'name': i.$2.name, 'size': i.$2.size},
        ],
      }),
    );
    final offerReq = await client.postUrl(base.replace(path: '/offer', queryParameters: {'id': id}));
    offerReq.headers.contentType = ContentType.json;
    offerReq.write(jsonEncode({'offer': base64.encode(sealRecord(session.box, 0, 0, offer))}));
    // A pessoa do outro lado ainda vai responder: espera, mas não para sempre.
    final offerRes = await offerReq.close().timeout(const Duration(minutes: 2));
    await offerRes.drain<void>();
    check(offerRes);

    var sent = 0;
    for (final (index, (path, f)) in items.indexed) {
      final req = await client.putUrl(base.replace(path: '/file', queryParameters: {'id': id, 'i': '$index'}));
      var counter = 0;
      await req.addStream(
        File(path).openRead().map((chunk) {
          sent += chunk.length;
          onProgress?.call(sent, total, f.name);
          return sealRecord(session.box, index + 1, counter++, chunk);
        }),
      );
      final res = await req.close().timeout(const Duration(minutes: 1));
      await res.drain<void>();
      if (res.statusCode != HttpStatus.ok) throw NearbyRejected(currentL10n.networkNearbySendFailed(f.name));
    }
    final done = await client.postUrl(base.replace(path: '/done', queryParameters: {'id': id}));
    done.add(sealRecord(session.box, 0, 1, utf8.encode('done')));
    await (await done.close()).drain<void>();
    return true;
  } finally {
    client.close(force: true);
  }
}
