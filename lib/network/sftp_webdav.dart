import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:xml/xml.dart';

import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'remote_fs.dart';
import 'remote_stream.dart';

/// Decide se confia na chave do servidor SSH. Recebe "tipo SHA256:base64"; true = conectar.
typedef HostKeyCheck = FutureOr<bool> Function(String fingerprint);

/// No formato do OpenSSH: MD5 em hex com ":" (16 bytes) ou "SHA256:…", que o dartssh2 já entrega pronto em texto.
String formatFingerprint(String type, Uint8List digest) => digest.length == 16
    ? '$type MD5:${digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join(':')}'
    : '$type ${utf8.decode(digest)}';

/// Fora do Windows a criptografia é Dart puro, e o AES-GCM (o padrão sem ChaCha20) é umas 8 vezes mais lento que
/// o AES-CTR com HMAC.
const _ciphers = [
  SSHCipherType.chacha20poly1305,
  SSHCipherType.aes128ctr,
  SSHCipherType.aes192ctr,
  SSHCipherType.aes256ctr,
  SSHCipherType.aes128gcm,
  SSHCipherType.aes256gcm,
];

class SftpFs implements RemoteFs, RangeReader {
  SftpFs._(this._ssh, this._sftp);
  final SSHClient _ssh;
  final SftpClient _sftp;

  static Future<SftpFs> connect({
    required String host,
    int? port,
    required String user,
    required String password,
    String? privateKey, // PEM/OpenSSH; aí [password] é a senha da chave ('' = sem senha)
    required HostKeyCheck checkHostKey,
  }) async {
    // Decifrar a chave (bcrypt do OpenSSH) leva segundos: fora do isolate da interface.
    final keys = privateKey == null
        ? null
        : await Isolate.run(() => SSHKeyPair.fromPem(privateKey, password.isEmpty ? null : password));
    final socket = await SSHSocket.connect(host, port ?? 22, timeout: const Duration(seconds: 20));
    final answered = Completer<void>(); // o servidor falou SSH de verdade
    final ssh = SSHClient(
      socket,
      username: user,
      identities: keys,
      algorithms: SSHAlgorithms(cipher: Platform.isWindows ? null : _ciphers),
      onPasswordRequest: keys == null ? () => password : null,
      onVerifyHostKey: (type, fingerprint) {
        if (!answered.isCompleted) answered.complete();
        return checkHostKey(formatFingerprint(type, fingerprint));
      },
    );
    try {
      final sftp = ssh.sftp();
      // Porta de outro serviço (um FTP, por exemplo) aceita a conexão e nunca responde: sem isto, gira para sempre.
      await Future.any([answered.future, sftp]).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          sftp.ignore();
          throw SocketException(currentL10n.networkNotSftp);
        },
      );
      return SftpFs._(ssh, await sftp);
    } catch (_) {
      ssh.close();
      rethrow;
    }
  }

  /// Pasta inicial do usuário no servidor (ex.: /home/fulano).
  Future<String> home() => _sftp.absolute('.');

  @override
  Future<List<RemoteEntry>> list(String path) async => [
    for (final n in await _sftp.listdir(path))
      if (n.filename != '.' && n.filename != '..')
        RemoteEntry(
          path: remoteJoin(path, n.filename),
          isDir: n.attr.isDirectory,
          size: n.attr.size ?? 0,
          modified: n.attr.modifyTime == null ? null : DateTime.fromMillisecondsSinceEpoch(n.attr.modifyTime! * 1000),
        ),
  ];

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) async {
    final file = await _sftp.open(entry.path);
    try {
      await saveRemote(
        entry,
        localDir,
        resume: resume,
        onBytes: onBytes,
        open: (offset) async => (file.read(offset: offset), offset),
      );
    } finally {
      await file.close();
    }
  }

  @override
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end) async {
    final file = await _sftp.open(entry.path);
    Stream<List<int>> body() async* {
      try {
        yield* file.read(offset: start, length: end - start + 1);
      } finally {
        await file.close();
      }
    }

    return body();
  }

  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) async {
    await uploadViaPart(this, remoteDir, name ?? baseName(localFile), (part) async {
      final file = await _sftp.open(
        remoteJoin(remoteDir, part),
        mode: SftpFileOpenMode.create | SftpFileOpenMode.write | SftpFileOpenMode.truncate,
      );
      try {
        await file.write(counted(File(localFile).openRead(), onBytes).map(Uint8List.fromList)).done;
      } finally {
        await file.close();
      }
    });
  }

  @override
  Future<void> mkdir(String path) => _sftp.mkdir(path);

  @override
  Future<void> delete(RemoteEntry entry) async {
    if (!entry.isDir) return _sftp.remove(entry.path);
    // O rmdir só apaga pasta vazia. Links aparecem como arquivo: sai o link, não o que ele aponta.
    for (final e in await list(entry.path)) {
      await delete(e);
    }
    await _sftp.rmdir(entry.path);
  }

  @override
  Future<void> rename(RemoteEntry entry, String newName) =>
      _sftp.rename(entry.path, remoteJoin(remoteParent(entry.path), newName));

  @override
  Future<void> close() async {
    await _sftp.close();
    _ssh.close();
  }
}

Map<String, String> rangeHeader(int offset) => offset == 0 ? const {} : {HttpHeaders.rangeHeader: 'bytes=$offset-'};

/// Só o 206 continua de [offset]; quem responde 200 ignorou o pedido e manda o arquivo inteiro.
(HttpClientResponse, int) rangeStart(HttpClientResponse res, int offset) =>
    (res, res.statusCode == HttpStatus.partialContent ? offset : 0);

/// WebDAV mínimo (Nextcloud, ownCloud, NAS): PROPFIND/GET/PUT/MKCOL/DELETE sobre HTTP(S).
/// [baseUrl] é a raiz, ex.: https://nuvem.exemplo.com/remote.php/dav/files/usuario/
class WebDavFs implements RemoteFs, RangeReader {
  WebDavFs(String baseUrl, String user, String password)
    : _base = Uri.parse(baseUrl.endsWith('/') ? baseUrl : '$baseUrl/'),
      _auth = 'Basic ${base64.encode(utf8.encode('$user:$password'))}' {
    _http.connectionTimeout = const Duration(seconds: 20);
  }

  final Uri _base;
  final String _auth;
  final _http = HttpClient();

  Uri _url(String path) => _base.replace(
    pathSegments: [
      ..._base.pathSegments.where((s) => s.isNotEmpty),
      ...path.split('/').where((s) => s.isNotEmpty),
      if (path.endsWith('/') && path != '/') '',
    ],
  );

  /// Caminho remoto ("/a/b") a partir do href devolvido pelo servidor.
  String _relative(String href) {
    final full = Uri.decodeComponent(Uri.parse(href).path);
    final base = Uri.decodeComponent(_base.path);
    if ('$full/' == base) return '/'; // a própria raiz, sem a barra final
    final rel = full.startsWith(base) ? full.substring(base.length) : full;
    final trimmed = rel.endsWith('/') ? rel.substring(0, rel.length - 1) : rel;
    return '/$trimmed';
  }

  Future<HttpClientResponse> _send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    Object? body,
    OnBytes? onBytes,
  }) async {
    final req = await _http.openUrl(method, _url(path));
    req.headers.set(HttpHeaders.authorizationHeader, _auth);
    headers.forEach(req.headers.set);
    if (body is String) {
      // Tamanho explícito: vários servidores WebDAV não aceitam corpo "chunked" no PROPFIND.
      final bytes = utf8.encode(body);
      req.headers.contentType = ContentType('application', 'xml', charset: 'utf-8');
      req.contentLength = bytes.length;
      req.add(bytes);
    } else if (body is File) {
      req.contentLength = await body.length();
      await req.addStream(counted(body.openRead(), onBytes));
    } else {
      req.contentLength = 0;
    }
    final res = await req.close();
    if (res.statusCode >= 400) {
      await res.drain<void>();
      throw HttpException(
        res.statusCode == 401
            ? currentL10n.networkWrongCredentials
            : currentL10n.networkServerResponded('${res.statusCode}'),
        uri: _url(path),
      );
    }
    return res;
  }

  @override
  Future<List<RemoteEntry>> list(String path) async {
    const body =
        '<?xml version="1.0"?><d:propfind xmlns:d="DAV:"><d:prop>'
        '<d:resourcetype/><d:getcontentlength/><d:getlastmodified/></d:prop></d:propfind>';
    final res = await _send('PROPFIND', path.endsWith('/') ? path : '$path/', headers: {'Depth': '1'}, body: body);
    return parsePropfind(await res.transform(utf8.decoder).join(), self: path, relative: _relative);
  }

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) async {
    await saveRemote(
      entry,
      localDir,
      resume: resume,
      onBytes: onBytes,
      open: (offset) async => rangeStart(await _send('GET', entry.path, headers: rangeHeader(offset)), offset),
    );
  }

  @override
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end) async =>
      partialBody(await _send('GET', entry.path, headers: rangeOf(start, end)), start);

  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) => uploadViaPart(
    this,
    remoteDir,
    name ?? baseName(localFile),
    (part) async =>
        (await _send('PUT', remoteJoin(remoteDir, part), body: File(localFile), onBytes: onBytes)).drain<void>(),
  );

  @override
  Future<void> mkdir(String path) async => (await _send('MKCOL', '$path/')).drain<void>();

  @override
  Future<void> delete(RemoteEntry entry) async =>
      (await _send('DELETE', entry.isDir ? '${entry.path}/' : entry.path)).drain<void>();

  @override
  Future<void> rename(RemoteEntry entry, String newName) async {
    final slash = entry.isDir ? '/' : '';
    final target = remoteJoin(remoteParent(entry.path), newName) + slash;
    final headers = {'Destination': _url(target).toString(), 'Overwrite': 'F'};
    await (await _send('MOVE', entry.path + slash, headers: headers)).drain<void>();
  }

  @override
  Future<void> close() async => _http.close(force: true);
}

/// Lê a resposta multistatus de um PROPFIND (separado para poder testar sem servidor).
List<RemoteEntry> parsePropfind(String xml, {required String self, required String Function(String href) relative}) {
  final doc = XmlDocument.parse(xml);
  final selfNorm = self.endsWith('/') && self.length > 1 ? self.substring(0, self.length - 1) : self;
  final out = <RemoteEntry>[];
  for (final r in doc.findAllElements('response', namespaceUri: 'DAV:')) {
    final href = r.findElements('href', namespaceUri: 'DAV:').firstOrNull?.innerText;
    if (href == null) continue;
    final path = relative(href);
    if (path == selfNorm || (selfNorm == '/' && path == '/')) continue; // a própria pasta
    String? prop(String name) => r.findAllElements(name, namespaceUri: 'DAV:').firstOrNull?.innerText;
    final isDir = r.findAllElements('collection', namespaceUri: 'DAV:').isNotEmpty;
    DateTime? modified;
    try {
      final m = prop('getlastmodified');
      if (m != null) modified = HttpDate.parse(m);
    } on FormatException {
      modified = null;
    }
    out.add(
      RemoteEntry(
        path: path,
        isDir: isDir,
        size: int.tryParse(prop('getcontentlength') ?? '') ?? 0,
        modified: modified,
      ),
    );
  }
  return out;
}
