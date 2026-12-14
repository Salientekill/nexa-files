import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/app_state.dart';
import '../l10n/l10n.dart';

const _timeout = Duration(seconds: 20);

/// Lê [path] de [start] a [end] (inclusive) por FTP. A biblioteca de FTP não sabe começar do meio (REST), então
/// cada trecho usa uma conexão própria, sempre passiva. Cancelar a leitura fecha a conexão.
Future<Stream<List<int>>> ftpRange(
  RemoteServer server,
  String password,
  String path,
  int start,
  int end, {
  bool Function(X509Certificate)? onBadCertificate,
}) async {
  final port = server.port ?? server.kind.defaultPort;
  Future<Socket> tls(Socket s) => SecureSocket.secure(s, host: server.host, onBadCertificate: onBadCertificate);

  Socket ctrl = await Socket.connect(server.host, port, timeout: _timeout);
  Socket? data;
  void close() {
    data?.destroy();
    ctrl.destroy();
  }

  try {
    if (server.ftpSecurity == 'ftps') ctrl = await tls(ctrl);
    var lines = _lines(ctrl);

    Future<(int, String)> reply() async {
      String? multi; // "211-..." continua até "211 ..."
      while (await lines.moveNext().timeout(_timeout)) {
        final line = lines.current;
        if (line.length < 4) continue;
        final code = int.tryParse(line.substring(0, 3));
        if (multi == null && code != null && line[3] == '-') multi = line.substring(0, 3);
        if (code != null && line[3] == ' ' && (multi == null || line.startsWith(multi))) return (code, line);
      }
      throw const SocketException.closed();
    }

    Future<(int, String)> send(String command) {
      // Um nome com quebra de linha viraria outro comando.
      if (command.contains(RegExp(r'[\r\n\x00]'))) {
        throw FileSystemException(currentL10n.networkFolderInaccessible, path);
      }
      ctrl.add(utf8.encode('$command\r\n'));
      return reply();
    }

    Future<void> need(String command, Set<int> codes) async {
      final (code, text) = await send(command);
      if (!codes.contains(code)) throw FileSystemException('FTP: $text', path);
    }

    await reply();
    if (server.ftpSecurity == 'ftpes') {
      await need('AUTH TLS', {234});
      ctrl = await tls(ctrl);
      lines = _lines(ctrl);
    }
    final (user, _) = await send('USER ${server.user.isEmpty ? 'anonymous' : server.user}');
    if (user != 230) await need('PASS $password', {230, 202});
    final secure = server.ftpSecurity != 'ftp';
    if (secure) {
      await need('PBSZ 0', {200});
      await need('PROT P', {200});
    }
    await need('TYPE I', {200});
    // Só a porta: o endereço que o PASV devolve costuma estar errado atrás de um roteador.
    var (code, text) = await send('EPSV');
    int? dataPort = code == 229 ? int.tryParse(RegExp(r'\|(\d+)\|').firstMatch(text)?.group(1) ?? '') : null;
    if (dataPort == null) {
      (code, text) = await send('PASV');
      final m = code == 227 ? RegExp(r'(\d+),(\d+)\)?\.?\s*$').firstMatch(text) : null;
      if (m == null) throw FileSystemException('FTP: $text', path);
      dataPort = int.parse(m.group(1)!) * 256 + int.parse(m.group(2)!);
    }
    data = await Socket.connect(server.host, dataPort, timeout: _timeout);
    if (start > 0) await need('REST $start', {350});
    await need('RETR $path', {125, 150});
    if (secure) data = await tls(data);
  } on Object {
    close();
    rethrow;
  }

  Stream<List<int>> body() async* {
    var left = end - start + 1;
    try {
      await for (final chunk in data!) {
        yield chunk.length <= left ? chunk : chunk.sublist(0, left);
        left -= chunk.length;
        if (left <= 0) return;
      }
    } finally {
      close();
    }
  }

  return body();
}

StreamIterator<String> _lines(Socket s) =>
    StreamIterator(const Utf8Decoder(allowMalformed: true).bind(s).transform(const LineSplitter()));
