import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'net_util.dart';
import 'remote_fs.dart' show partSuffix;

// "Remetente" (como no ES): envia arquivos para outro aparelho com o Nexa na mesma rede Wi-Fi
// (celular ↔ celular ou celular ↔ PC). Descoberta por broadcast UDP; transferência por HTTP.
// Quem recebe sempre confirma a oferta antes de qualquer byte ser gravado.

const nearbyDiscoveryPort = 45454;
const _probe = 'NEXA-NEARBY?';
const _maxFiles = 20000;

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
  const NearbyOffer(this.sender, this.host, this.files);
  final String sender;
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

class _Session {
  _Session(this.token, this.offer) : pending = {for (final f in offer.files) f.name: f.size};
  final String token;
  final NearbyOffer offer;
  final Map<String, int> pending; // nome -> tamanho declarado, ainda não recebido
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

  HttpServer? _http;
  RawDatagramSocket? _udp;
  _Session? _session;
  bool _asking = false;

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
        case ('POST', '/offer'):
          await _offer(req);
        case ('PUT', '/file'):
          await _file(req);
        case ('POST', '/done'):
          _done(req);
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

  Future<void> _offer(HttpRequest req) async {
    final res = req.response;
    // Quem enviava sumiu no meio: libera para a próxima oferta.
    if (_session != null && DateTime.now().difference(_session!.lastActivity) > const Duration(minutes: 1)) {
      _session = null;
    }
    if (_session != null || _asking) {
      res.statusCode = HttpStatus.conflict; // já recebendo de alguém
      return;
    }
    const maxOffer = 4 * 1024 * 1024;
    if (req.contentLength > maxOffer) throw const FormatException('oferta grande demais');
    // Lê com limite mesmo sem Content-Length: qualquer aparelho da rede pode mandar a oferta.
    final bytes = <int>[];
    await for (final chunk in req.timeout(const Duration(seconds: 15))) {
      bytes.addAll(chunk);
      if (bytes.length > maxOffer) throw const FormatException('oferta grande demais');
    }
    final body = utf8.decode(bytes);
    final j = jsonDecode(body) as Map<String, dynamic>;
    final files = [for (final f in j['files'] as List) NearbyFile(f['name'] as String, (f['size'] as num).toInt())];
    if (files.isEmpty || files.length > _maxFiles || files.any((f) => !isSafeRelativeName(f.name) || f.size < 0)) {
      throw const FormatException('oferta inválida');
    }
    final host = req.connectionInfo?.remoteAddress.address ?? '?';
    final offer = NearbyOffer(cleanPeerName(j['sender'] as String?), host, files);
    _asking = true;
    final ok = await accept(offer).whenComplete(() => _asking = false);
    if (!ok) {
      res.statusCode = HttpStatus.forbidden;
      return;
    }
    final session = _session = _Session(randomToken(24), offer);
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode({'token': session.token}));
  }

  /// O token vai em HTTP puro: quem escuta o Wi-Fi poderia copiá-lo. Só aceita do mesmo endereço que fez a oferta
  /// (o que o usuário viu e aprovou na tela).
  bool _fromOfferer(HttpRequest req, _Session s) =>
      req.uri.queryParameters['token'] == s.token && req.connectionInfo?.remoteAddress.address == s.offer.host;

  Future<void> _file(HttpRequest req) async {
    final s = _session;
    final name = req.uri.queryParameters['name'] ?? '';
    if (s == null || !_fromOfferer(req, s) || !s.pending.containsKey(name)) {
      req.response.statusCode = HttpStatus.forbidden;
      return;
    }
    final declared = s.pending.remove(name)!;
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
        req.map((chunk) {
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

  void _done(HttpRequest req) {
    final s = _session;
    if (s == null || !_fromOfferer(req, s)) {
      req.response.statusCode = HttpStatus.forbidden;
      return;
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

/// Envia [paths] para [peer]. Lança [NearbyRejected] se o outro lado recusar ou estiver ocupado.
Future<void> sendToPeer(
  NearbyPeer peer,
  List<String> paths, {
  required String senderName,
  void Function(int sent, int total, String current)? onProgress,
}) async {
  final items = await expandForSending(paths);
  if (items.isEmpty) throw NearbyRejected(currentL10n.networkNearbyNothingToSend);
  final total = items.fold<int>(0, (s, i) => s + i.$2.size);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  final base = Uri(scheme: 'http', host: peer.host, port: peer.port);
  try {
    final offerReq = await client.postUrl(base.replace(path: '/offer'));
    offerReq.headers.contentType = ContentType.json;
    offerReq.write(
      jsonEncode({
        'sender': senderName,
        'files': [
          for (final i in items) {'name': i.$2.name, 'size': i.$2.size},
        ],
      }),
    );
    // A pessoa do outro lado ainda vai responder: espera, mas não para sempre.
    final offerRes = await offerReq.close().timeout(const Duration(minutes: 2));
    final body = await utf8.decoder.bind(offerRes).join();
    if (offerRes.statusCode == HttpStatus.forbidden) throw NearbyRejected(currentL10n.networkNearbyDeclined);
    if (offerRes.statusCode == HttpStatus.conflict) throw NearbyRejected(currentL10n.networkNearbyBusy);
    if (offerRes.statusCode != HttpStatus.ok) {
      throw NearbyRejected(currentL10n.networkNearbyFailedCode('${offerRes.statusCode}'));
    }
    final token = (jsonDecode(body) as Map<String, dynamic>)['token'] as String;
    var sent = 0;
    for (final (path, f) in items) {
      final req = await client.putUrl(base.replace(path: '/file', queryParameters: {'token': token, 'name': f.name}));
      req.contentLength = f.size;
      await req.addStream(
        File(path).openRead().map((chunk) {
          sent += chunk.length;
          onProgress?.call(sent, total, f.name);
          return chunk;
        }),
      );
      final res = await req.close().timeout(const Duration(minutes: 1));
      await res.drain<void>();
      if (res.statusCode != HttpStatus.ok) throw NearbyRejected(currentL10n.networkNearbySendFailed(f.name));
    }
    final done = await client.postUrl(base.replace(path: '/done', queryParameters: {'token': token}));
    await (await done.close()).drain<void>();
  } finally {
    client.close(force: true);
  }
}
