import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pinenacl/x25519.dart' show EncryptedMessage, SecretBox;

import 'net_util.dart';
import 'spake2.dart';

// Enviar e receber fora da mesma rede por código curto, com o protocolo do Magic Wormhole
// (https://magic-wormhole.readthedocs.io). Um servidor público só apresenta os dois aparelhos; o arquivo vai direto
// entre eles quando dá e, quando não, por um retransmissor público. Nos dois casos, cifrado de ponta a ponta.

const wormholeAppId = 'lothar.com/wormhole/text-or-file-xfer'; // o mesmo dos outros apps, para conversar com eles
const _mailboxUrl = 'wss://relay.magic-wormhole.io/v1';
const _relayHost = 'transit.magic-wormhole.io', _relayPort = 4001;

enum WormholeError { wrongCode, notFound, declined, unreachable, interrupted, service }

class WormholeException implements Exception {
  const WormholeException(this.error, [this.detail = '']);
  final WormholeError error;
  final String detail;
  @override
  String toString() => 'WormholeException(${error.name}) $detail';
}

/// O que o outro lado quer mandar. [isFolder]: vem como zip, para ser aberto numa pasta [name].
class WormholeOffer {
  const WormholeOffer(this.name, this.size, {this.isFolder = false, this.files = 1, this.unpacked = 0});
  final String name;
  final int size;
  final bool isFolder;
  final int files, unpacked;

  Map<String, Object?> toJson() => isFolder
      ? {
          'directory': {
            'mode': 'zipfile/deflated',
            'dirname': name,
            'zipsize': size,
            'numbytes': unpacked,
            'numfiles': files,
          },
        }
      : {
          'file': {'filename': name, 'filesize': size},
        };

  /// Vem de fora: lança [FormatException] no que não fizer sentido.
  static WormholeOffer parse(Object? json) {
    switch (json) {
      case {'file': {'filename': final String name, 'filesize': final int size}} when size >= 0:
        return WormholeOffer(name, size);
      case {
            'directory': {
              'mode': final String mode,
              'dirname': final String name,
              'zipsize': final int size,
              'numbytes': final int unpacked,
              'numfiles': final int files,
            },
          }
          when mode.startsWith('zipfile') && size >= 0 && unpacked >= 0 && files >= 0:
        return WormholeOffer(name, size, isFolder: true, files: files, unpacked: unpacked);
      default:
        throw const FormatException('oferta que este app não entende');
    }
  }
}

/// "7 123 456" e "7-Guitarra-Azul" valem como digitados com hífen e minúsculas.
String normalizeWormholeCode(String typed) =>
    typed.trim().toLowerCase().replaceAll(RegExp(r'[\s\-–—]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

bool isWormholeCode(String code) => RegExp(r'^\d{1,9}-\S.*$').hasMatch(code);

/// Só números: dá para ditar em qualquer idioma. Cada código serve para uma tentativa.
String _newSecret() {
  final r = Random.secure();
  String three() => '${r.nextInt(1000)}'.padLeft(3, '0');
  return '${three()}-${three()}';
}

Uint8List _open(SecretBox box, Uint8List sealed) => box.decrypt(EncryptedMessage.fromList(sealed));

/// A conversa pelo servidor de apresentação: troca a chave e depois mensagens curtas cifradas.
class _Mailbox {
  _Mailbox._(this._ws, this._appId);

  final WebSocket _ws;
  final String _appId;
  final _side = randomToken(10);
  final _server = StreamController<Map<String, dynamic>>.broadcast();
  final _phases = <String, (String side, Uint8List body)>{};
  final _arrived = StreamController<void>.broadcast();
  late final Uint8List key;
  Object? _failure;
  String? _mailbox;
  int _sent = 0, _read = 0;

  static Future<_Mailbox> connect(String url, String appId) async {
    final WebSocket ws;
    try {
      ws = await WebSocket.connect(url).timeout(const Duration(seconds: 20));
    } on Object catch (e) {
      throw WormholeException(WormholeError.service, '$e');
    }
    ws.pingInterval = const Duration(seconds: 25);
    final m = _Mailbox._(ws, appId);
    ws.listen(m._onData, onDone: () => m._fail(const WormholeException(WormholeError.interrupted)), onError: m._fail);
    m._send({'type': 'bind', 'appid': appId, 'side': m._side});
    return m;
  }

  void _send(Map<String, Object?> m) => _ws.add(jsonEncode({...m, 'id': randomToken(2)}));

  void _fail(Object e) {
    _failure ??= e;
    _arrived.add(null);
    if (!_server.isClosed) _server.add(const {'type': 'failure'});
  }

  void _onData(Object? data) {
    try {
      final m = jsonDecode(data! as String) as Map<String, dynamic>;
      switch (m['type']) {
        case 'welcome':
          if ((m['welcome'] as Map?)?['error'] case final e?) _fail(WormholeException(WormholeError.service, '$e'));
        case 'error':
          _fail(WormholeException(WormholeError.service, '${m['error']}'));
        case 'message' when m['side'] != _side && _phases.length < 100:
          _phases.putIfAbsent(m['phase'] as String, () => (m['side'] as String, _unhex(m['body'] as String)));
          _arrived.add(null);
        default:
          _server.add(m);
      }
    } on Object catch (e) {
      _fail(WormholeException(WormholeError.service, '$e'));
    }
  }

  Future<Map<String, dynamic>> _ask(Map<String, Object?> request, String reply) async {
    final answer = _server.stream.firstWhere((m) => m['type'] == reply || m['type'] == 'failure');
    _send(request);
    final m = await answer.timeout(
      const Duration(seconds: 20),
      onTimeout: () => throw const WormholeException(WormholeError.service),
    );
    if (_failure case final e?) throw e;
    return m;
  }

  Future<String> allocate() async => (await _ask({'type': 'allocate'}, 'allocated'))['nameplate'] as String;

  Future<(String, Uint8List)> _phase(String name) async {
    while (true) {
      if (_phases.remove(name) case final found?) return found;
      if (_failure case final e?) throw e;
      await _arrived.stream.first;
    }
  }

  void _add(String phase, List<int> body) => _send({'type': 'add', 'phase': phase, 'body': _hex(body)});

  Uint8List _phaseKey(String side, String phase) => hkdfBytes(key, [
    ...utf8.encode('wormhole:phase:'),
    ...sha256.convert(utf8.encode(side)).bytes,
    ...sha256.convert(utf8.encode(phase)).bytes,
  ]);

  void _addSealed(String phase, Object json) =>
      _add(phase, SecretBox(_phaseKey(_side, phase)).encrypt(utf8.encode(jsonEncode(json))).toList());

  Future<Object?> _sealed(String phase) async {
    final (side, body) = await _phase(phase);
    try {
      return jsonDecode(utf8.decode(_open(SecretBox(_phaseKey(side, phase)), body)));
    } on Object {
      throw const WormholeException(WormholeError.wrongCode); // chaves diferentes: o código foi digitado errado
    }
  }

  /// Entra na conversa de [code] e combina a chave. [patience]: quanto esperar pelo outro lado; null = sem limite.
  Future<void> open(String code, {Duration? patience}) async {
    final nameplate = code.split('-').first;
    _mailbox = (await _ask({'type': 'claim', 'nameplate': nameplate}, 'claimed'))['mailbox'] as String;
    _send({'type': 'open', 'mailbox': _mailbox});
    final pake = Spake2(code, _appId);
    _add('pake', utf8.encode(jsonEncode({'pake_v1': _hex(pake.message)})));
    final theirs = _phase('pake');
    final (_, body) = await (patience == null
        ? theirs
        : theirs.timeout(patience, onTimeout: () => throw const WormholeException(WormholeError.notFound)));
    key = pake.finish(_unhex((jsonDecode(utf8.decode(body)) as Map)['pake_v1'] as String));
    _send({'type': 'release', 'nameplate': nameplate}); // o número fica livre para outras pessoas
    _addSealed('version', {'app_versions': <String, Object>{}});
    await _sealed(
      'version',
    ).timeout(const Duration(seconds: 30), onTimeout: () => throw const WormholeException(WormholeError.interrupted));
  }

  void send(Map<String, Object?> message) => _addSealed('${_sent++}', message);

  /// Próxima mensagem. O outro lado desistir ou recusar chega como {"error": ...}.
  Future<Map<String, dynamic>> next() async {
    final m = await _sealed('${_read++}');
    if (m is! Map<String, dynamic>) throw const FormatException('mensagem inválida');
    if (m['error'] case final e?) throw WormholeException(WormholeError.declined, '$e');
    return m;
  }

  Future<void> close({required bool happy}) async {
    try {
      if (_failure == null) {
        await _ask({
          'type': 'close',
          'mailbox': ?_mailbox,
          'mood': happy ? 'happy' : 'errory',
        }, 'closed').timeout(const Duration(seconds: 3));
      }
    } on Object {
      // só cortesia com o servidor: ele mesmo limpa as conversas abandonadas
    }
    await _ws.close().timeout(const Duration(seconds: 2), onTimeout: () {}).catchError((_) {});
  }
}

String _hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

Uint8List _unhex(String s) {
  if (s.length.isOdd || s.length > 1 << 20) throw const FormatException('hexadecimal inválido');
  return Uint8List.fromList([for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);
}

/// Conexão do arquivo, com leitura por quantidade.
class _Pipe {
  _Pipe(this.socket) : _in = StreamIterator(socket) {
    socket.setOption(SocketOption.tcpNoDelay, true);
    socket.done.ignore();
  }

  final Socket socket;
  final StreamIterator<Uint8List> _in;
  Uint8List _chunk = Uint8List(0);
  int _pos = 0;
  late SecretBox sealer, opener;
  int _sentRecords = 0, _readRecords = 0;

  Future<Uint8List> read(int n) async {
    final out = Uint8List(n);
    for (var got = 0; got < n;) {
      if (_pos == _chunk.length) {
        final more = await _in.moveNext().timeout(
          const Duration(minutes: 2),
          onTimeout: () => throw const WormholeException(WormholeError.interrupted, 'sem resposta'),
        );
        if (!more) throw const WormholeException(WormholeError.interrupted);
        _chunk = _in.current;
        _pos = 0;
        continue;
      }
      final take = min(n - got, _chunk.length - _pos);
      out.setRange(got, got + take, _chunk, _pos);
      got += take;
      _pos += take;
    }
    return out;
  }

  Future<void> expect(String text) async {
    final want = latin1.encode(text), got = await read(want.length);
    for (var i = 0; i < want.length; i++) {
      if (want[i] != got[i]) throw const WormholeException(WormholeError.interrupted, 'resposta inesperada');
    }
  }

  static Uint8List _nonce(int n) => Uint8List(24)..buffer.asByteData().setUint64(16, n);

  Uint8List seal(List<int> data) {
    final sealed = sealer.encrypt(Uint8List.fromList(data), nonce: _nonce(_sentRecords++));
    return Uint8List(4 + sealed.length)
      ..buffer.asByteData().setUint32(0, sealed.length)
      ..setAll(4, sealed);
  }

  Future<Uint8List> record() async {
    final size = (await read(4)).buffer.asByteData().getUint32(0);
    if (size < 40 || size > 16 << 20) throw const WormholeException(WormholeError.interrupted, 'bloco inválido');
    final sealed = await read(size);
    // O número do bloco está na abertura: repetir, pular ou trocar a ordem é percebido.
    final want = _nonce(_readRecords++);
    for (var i = 0; i < 24; i++) {
      if (sealed[i] != want[i]) throw const WormholeException(WormholeError.interrupted, 'bloco fora de ordem');
    }
    return _open(opener, sealed);
  }
}

typedef WormholeAddress = ({String host, int port});

/// Acha um caminho entre os dois aparelhos: direto, se algum conseguir chegar no outro, ou pelo retransmissor.
class _Transit {
  _Transit(this._key, {required this.sender, required this.relay});

  final Uint8List _key;
  final bool sender;
  final WormholeAddress relay;
  final _open = <Socket>{};
  final _winner = Completer<_Pipe>()..future.ignore(); // cancelar antes de conectar não é erro solto
  ServerSocket? _server;

  Future<Map<String, Object?>> hints() async {
    final server = _server = await ServerSocket.bind(InternetAddress.anyIPv6, 0).catchError(
      (_) => ServerSocket.bind(InternetAddress.anyIPv4, 0), // aparelho sem IPv6
    );
    server.listen((s) {
      // A porta fica aberta para a rede: quem só conecta e cala não pode acumular.
      if (_open.length > 20) return s.destroy();
      Timer(const Duration(seconds: 20), () {
        if (_open.remove(s)) s.destroy();
      });
      _try(() async => s);
    }, onError: (_) {});
    final own = [
      for (final i in await NetworkInterface.list())
        for (final a in i.addresses)
          if (!a.isLoopback && !a.isLinkLocal) a.address,
    ];
    return {
      'abilities-v1': [
        {'type': 'direct-tcp-v1'},
        {'type': 'relay-v1'},
      ],
      'hints-v1': [
        for (final host in own.take(8))
          {'type': 'direct-tcp-v1', 'priority': 0.0, 'hostname': host, 'port': server.port},
        {
          'type': 'relay-v1',
          'hints': [
            {'type': 'direct-tcp-v1', 'priority': 0.0, 'hostname': relay.host, 'port': relay.port},
          ],
        },
      ],
    };
  }

  static List<WormholeAddress> _addresses(Object? hints) => [
    for (final h in hints is List ? hints : const <Object?>[])
      if (h case {'type': 'direct-tcp-v1', 'hostname': final String host, 'port': final int port}
          when port > 0 && port < 65536)
        (host: host, port: port),
  ];

  Future<_Pipe> connect(Map<String, dynamic> theirs) async {
    final hints = theirs['hints-v1'];
    final direct = _addresses(hints).take(10).toList();
    final relays = {
      relay,
      for (final h in hints is List ? hints : const <Object?>[])
        if (h case {'type': 'relay-v1', 'hints': final Object list}) ..._addresses(list).take(2),
    }.take(4);
    for (final a in direct) {
      _try(() => _dial(a));
    }
    // O caminho direto é mais rápido e não ocupa o retransmissor: ganha uma pequena vantagem.
    final wait = Timer(Duration(seconds: direct.isEmpty ? 0 : 2), () {
      for (final a in relays) {
        _try(() => _dial(a), relayed: true);
      }
    });
    try {
      final pipe = await _winner.future.timeout(
        const Duration(seconds: 60),
        onTimeout: () => throw const WormholeException(WormholeError.unreachable),
      );
      pipe
        ..sealer = SecretBox(hkdf(_key, 'transit_record_${sender ? 'sender' : 'receiver'}_key'))
        ..opener = SecretBox(hkdf(_key, 'transit_record_${sender ? 'receiver' : 'sender'}_key'));
      return pipe;
    } finally {
      wait.cancel();
      close();
    }
  }

  Future<Socket> _dial(WormholeAddress a) => Socket.connect(a.host, a.port, timeout: const Duration(seconds: 15));

  Future<void> _try(Future<Socket> Function() dial, {bool relayed = false}) async {
    Socket? socket;
    try {
      socket = await dial();
      if (_winner.isCompleted) return socket.destroy();
      _open.add(socket);
      final pipe = _Pipe(socket);
      if (relayed) {
        socket.write('please relay ${_hex(hkdf(_key, 'transit_relay_token'))} for side ${randomToken(16)}\n');
        await pipe.expect('ok\n'); // chega quando o outro lado também estiver lá
      }
      String hello(String who) => 'transit $who ${_hex(hkdf(_key, 'transit_$who'))} ready\n\n';
      socket.write(hello(sender ? 'sender' : 'receiver'));
      await pipe.expect(hello(sender ? 'receiver' : 'sender')); // prova que é quem tem o código
      if (sender) {
        if (_winner.isCompleted) {
          socket.write('nevermind\n');
          await socket.flush();
          return socket.destroy();
        }
        _open.remove(socket);
        _winner.complete(pipe);
        socket.write('go\n');
      } else {
        await pipe.expect('go\n');
        if (_winner.isCompleted) return socket.destroy();
        _open.remove(socket);
        _winner.complete(pipe);
      }
    } on Object {
      _open.remove(socket);
      socket?.destroy(); // este caminho não deu; os outros seguem tentando
    }
  }

  void close() {
    if (!_winner.isCompleted) _winner.completeError(const WormholeException(WormholeError.interrupted));
    _server?.close().ignore();
    for (final s in [..._open]) {
      s.destroy();
    }
  }
}

typedef WormholeProgress = void Function(int done, int total);

/// Uma transferência. [cancel] derruba as conexões: a função em andamento termina com [WormholeError.interrupted].
class Wormhole {
  Wormhole({this.mailboxUrl = _mailboxUrl, this.relay = (host: _relayHost, port: _relayPort)});

  final String mailboxUrl;
  final WormholeAddress relay;
  _Mailbox? _mail;
  _Transit? _transit;
  _Pipe? _pipe;
  bool _cancelled = false;

  void cancel() {
    _cancelled = true;
    _transit?.close();
    _pipe?.socket.destroy();
    _mail?._fail(const WormholeException(WormholeError.interrupted));
  }

  Future<T> _run<T>(Future<T> Function(_Mailbox mail) body) async {
    var happy = false;
    try {
      final mail = _mail = await _Mailbox.connect(mailboxUrl, wormholeAppId);
      if (_cancelled) throw const WormholeException(WormholeError.interrupted);
      final result = await body(mail);
      happy = true;
      return result;
    } on SocketException catch (e) {
      throw WormholeException(WormholeError.interrupted, e.message);
    } finally {
      _transit?.close();
      _pipe?.socket.destroy();
      await _mail?.close(happy: happy);
    }
  }

  _Transit _newTransit(_Mailbox mail, {required bool sender}) =>
      _transit = _Transit(hkdf(mail.key, '$wormholeAppId/transit-key'), sender: sender, relay: relay);

  /// Envia [path] como [offer]. [onCode] recebe o código assim que ele existe; [onPeer], quando o outro lado entra.
  Future<void> send(
    String path,
    WormholeOffer offer, {
    required void Function(String code) onCode,
    void Function()? onPeer,
    WormholeProgress? onProgress,
  }) => _run((mail) async {
    final code = '${await mail.allocate()}-${_newSecret()}';
    onCode(code);
    await mail.open(code);
    onPeer?.call();
    final transit = _newTransit(mail, sender: true);
    mail
      ..send({'transit': await transit.hints()})
      ..send({'offer': offer.toJson()});
    Map<String, dynamic>? theirs;
    var accepted = false;
    while (theirs == null || !accepted) {
      final m = await mail.next();
      if (m['transit'] case final Map<String, dynamic> t) theirs = t;
      if (m['answer'] case final Map<String, dynamic> a) {
        if (a['file_ack'] != 'ok') throw const WormholeException(WormholeError.declined);
        accepted = true;
      }
    }
    final pipe = _pipe = await transit.connect(theirs);
    var done = 0;
    final digest = _DigestSink();
    final hash = sha256.startChunkedConversion(digest);
    await pipe.socket.addStream(
      File(path).openRead().map((chunk) {
        hash.add(chunk);
        done += chunk.length;
        onProgress?.call(done, offer.size);
        return pipe.seal(chunk);
      }),
    );
    hash.close();
    if (done != offer.size) throw const WormholeException(WormholeError.interrupted, 'o arquivo mudou no meio');
    final ack = jsonDecode(utf8.decode(await pipe.record()));
    if (ack is! Map || ack['ack'] != 'ok' || (ack['sha256'] ?? digest.hex) != digest.hex) {
      throw const WormholeException(WormholeError.interrupted, 'o outro lado recebeu diferente');
    }
  });

  /// Recebe o que [code] oferece em [savePath], se [accept] concordar (o caminho vem dele; null = recusar).
  Future<WormholeOffer> receive(
    String code, {
    required Future<String?> Function(WormholeOffer offer) accept,
    WormholeProgress? onProgress,
  }) => _run((mail) async {
    await mail.open(code, patience: const Duration(seconds: 30));
    final transit = _newTransit(mail, sender: false);
    Map<String, dynamic>? theirs;
    WormholeOffer? offer;
    var told = false;
    while (theirs == null || offer == null) {
      final m = await mail.next();
      if (m['transit'] case final Map<String, dynamic> t) {
        theirs = t;
        if (!told) mail.send({'transit': await transit.hints()});
        told = true;
      }
      if (m.containsKey('offer')) {
        try {
          offer = WormholeOffer.parse(m['offer']);
        } on FormatException {
          mail.send({'error': 'unsupported offer'});
          rethrow;
        }
      }
    }
    final savePath = await accept(offer);
    if (savePath == null) {
      mail.send({'error': 'transfer rejected'});
      throw const WormholeException(WormholeError.declined);
    }
    mail.send({
      'answer': {'file_ack': 'ok'},
    });
    final pipe = _pipe = await transit.connect(theirs);
    final file = await File(savePath).open(mode: FileMode.write);
    try {
      final digest = _DigestSink();
      final hash = sha256.startChunkedConversion(digest);
      var done = 0;
      while (done < offer.size) {
        final chunk = await pipe.record();
        if ((done += chunk.length) > offer.size) throw const FormatException('veio mais do que o anunciado');
        hash.add(chunk);
        await file.writeFrom(chunk);
        onProgress?.call(done, offer.size);
      }
      hash.close();
      await file.close();
      pipe.socket.add(pipe.seal(utf8.encode(jsonEncode({'ack': 'ok', 'sha256': digest.hex}))));
      await pipe.socket.flush();
      await pipe.socket.close();
    } on Object {
      await file.close().catchError((_) {});
      await File(savePath).delete().catchError((_) => File(savePath));
      rethrow;
    }
    return offer;
  });
}

class _DigestSink implements Sink<Digest> {
  late final String hex;
  @override
  void add(Digest d) => hex = d.toString();
  @override
  void close() {}
}
