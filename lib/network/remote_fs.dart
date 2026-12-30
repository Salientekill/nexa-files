import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:ftpconnect/ftpconnect.dart';
import 'package:smb_connect/smb_connect.dart';

import '../core/app_state.dart';
import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'cloud_auth.dart';
import 'drive_fs.dart';
import 'dropbox_fs.dart';
import 'ftp_range.dart';
import 'google_auth.dart';
import 'onedrive_fs.dart';
import 'remote_stream.dart';
import 's3_fs.dart';
import 'server_passwords.dart';
import 'sftp_webdav.dart';

class RemoteEntry {
  const RemoteEntry({required this.path, required this.isDir, this.size = 0, this.modified, this.thumb});
  final String path;
  final bool isDir;
  final int size;
  final DateTime? modified;
  final String? thumb; // endereço da miniatura, quando o serviço tem uma (Google Drive)
  String get name => baseName(path);
}

String remoteJoin(String dir, String name) => dir.endsWith('/') ? '$dir$name' : '$dir/$name';

String remoteParent(String path) {
  final i = path.lastIndexOf('/');
  return i <= 0 ? '/' : path.substring(0, i);
}

/// Recebe os bytes de cada pedaço transferido. Lançar daqui interrompe a transferência (é como se cancela).
typedef OnBytes = void Function(int bytes);

Stream<List<int>> counted(Stream<List<int>> data, OnBytes? onBytes) => onBytes == null
    ? data
    : data.map((chunk) {
        onBytes(chunk.length);
        return chunk;
      });

/// Junta os pedaços da rede em blocos: no Android cada gravação no armazenamento tem um custo fixo alto, e a rede
/// entrega de poucos em poucos KB. Em rede lenta não espera encher, para o andamento não parecer parado.
Stream<List<int>> _inBlocks(Stream<List<int>> data, {int size = 1 << 19}) async* {
  final block = BytesBuilder(copy: false), age = Stopwatch()..start();
  try {
    await for (final chunk in data) {
      block.add(chunk);
      if (block.length < size && age.elapsedMilliseconds < 250) continue;
      yield block.takeBytes();
      age.reset();
    }
  } on Object {
    if (block.isNotEmpty) yield block.takeBytes(); // a conexão caiu: o que já veio serve para continuar
    rethrow;
  }
  if (block.isNotEmpty) yield block.takeBytes();
}

/// Corpo do [RemoteFs.download]. [open] recebe de onde continuar e devolve os dados e de onde eles começam de
/// fato (0 = este servidor só manda do início).
Future<void> saveRemote(
  RemoteEntry entry,
  String localDir, {
  required bool resume,
  required OnBytes? onBytes,
  required Future<(Stream<List<int>>, int)> Function(int offset) open,
}) async {
  if (!resume) {
    await saveStream(localDir, entry.name, counted((await open(0)).$1, onBytes));
    return;
  }
  final file = File(joinPath(localDir, entry.name));
  final have = await file.exists() ? await file.length() : 0;
  if (have > 0 && have == entry.size) return onBytes?.call(have);
  final (data, start) = await open(have < entry.size ? have : 0);
  if (start > 0) onBytes?.call(start);
  final out = file.openWrite(mode: start > 0 ? FileMode.append : FileMode.write);
  try {
    await out.addStream(counted(_inBlocks(data), onBytes));
    await out.close();
  } on Object {
    await out.close().catchError((_) {}); // guarda o que chegou
    rethrow;
  }
}

/// Nome vindo do servidor que pode virar arquivo local: não escapa da pasta ("..", barras, "C:").
bool isSafeRemoteName(String n) => n.isNotEmpty && n != '.' && n != '..' && !n.contains(RegExp(r'[/\\:\x00-\x1f]'));

const partSuffix = '.nexa-part';

/// Envia com nome temporário e só então troca pelo final. Conexão que cai no meio deixa um ".nexa-part", nunca
/// um arquivo cortado com o nome certo (o backup o daria como já enviado).
Future<void> uploadViaPart(RemoteFs fs, String dir, String name, Future<void> Function(String partName) put) async {
  final part = RemoteEntry(path: remoteJoin(dir, '$name$partSuffix'), isDir: false);
  try {
    await put(part.name);
  } on Object {
    await fs.delete(part).catchError((_) {});
    rethrow;
  }
  try {
    await fs.rename(part, name);
  } on Object {
    // Muitos servidores não renomeiam por cima. O antigo só sai de vez depois que o novo ficou no lugar.
    final old = (await fs.list(dir)).where((e) => e.name == name).firstOrNull;
    if (old == null || old.isDir) {
      await fs.delete(part).catchError((_) {});
      if (old == null) rethrow;
      throw FileSystemException(currentL10n.networkFolderSameName, old.path);
    }
    final aside = RemoteEntry(path: remoteJoin(dir, '$name.antigo$partSuffix'), isDir: false);
    await fs.delete(aside).catchError((_) {}); // sobra de uma troca interrompida
    await fs.rename(old, aside.name);
    try {
      await fs.rename(part, name);
    } on Object {
      await fs.rename(aside, name);
      rethrow;
    }
    await fs.delete(aside).catchError((_) {});
  }
}

/// Operações comuns a FTP e SMB. Caminhos remotos sempre com "/".
abstract class RemoteFs {
  Future<List<RemoteEntry>> list(String path);

  /// [resume]: usa exatamente `localDir/nome`, continua o que já houver ali e, se falhar, guarda o parcial.
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false});

  /// Envia (substituindo o de mesmo nome). [name]: nome no servidor; padrão, o do arquivo local.
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes});
  Future<void> mkdir(String path);
  Future<void> delete(RemoteEntry entry);

  /// Renomeia na mesma pasta; [newName] é só o nome, sem "/".
  Future<void> rename(RemoteEntry entry, String newName);
  Future<void> close();

  static Future<RemoteFs> connect(RemoteServer server, String password, {required HostKeyCheck checkHostKey}) async {
    switch (server.kind) {
      case RemoteKind.sftp:
        return SftpFs.connect(
          host: server.host,
          port: server.port,
          user: server.user,
          password: password,
          privateKey: server.keyAuth
              ? await ServerPasswords.readKey(server) ??
                    (throw FileSystemException(currentL10n.networkPrivateKeyNotFound))
              : null,
          checkHostKey: checkHostKey,
        );
      case RemoteKind.webdav:
        final fs = WebDavFs(server.host, server.user, password);
        await fs.list('/'); // valida URL e credenciais já na conexão
        return fs;
      case RemoteKind.s3:
        final fs = S3Fs(endpoint: server.host, accessKey: server.user, secretKey: password);
        await fs.list('/'); // valida endereço e chaves já na conexão
        return fs;
      case RemoteKind.gdrive:
        final fs = DriveFs(googleTokens(password));
        await fs.list('/');
        return fs;
      case RemoteKind.dropbox:
        final fs = DropboxFs(cloudTokens(dropboxApp, password));
        await fs.list('/');
        return fs;
      case RemoteKind.onedrive:
        final fs = OneDriveFs(
          cloudTokens(
            oneDriveApp,
            password,
            // Só troca o que está guardado: a conta pode ter sido removida enquanto esta tela seguia aberta.
            onRotate: (next) async {
              if (await ServerPasswords.read(server) != null) await ServerPasswords.save(server, next);
            },
          ),
        );
        await fs.list('/');
        return fs;
      case RemoteKind.ftp:
        String? seen, trusted;
        bool onBadCertificate(X509Certificate cert) {
          seen = certFingerprint(cert);
          return seen == trusted;
        }

        Future<_Ftp> open() async {
          final ftp = FTPConnect(
            server.host,
            port: server.port,
            user: server.user.isEmpty ? 'anonymous' : server.user,
            pass: password,
            timeout: 20,
            securityType: SecurityType.values.byName(server.ftpSecurity),
            transferMode: server.ftpActive ? TransferMode.active : TransferMode.passive,
            onBadCertificate: onBadCertificate,
          );
          if (!await ftp.connect()) throw SocketException(currentL10n.networkFtpLoginFailed);
          return _Ftp(ftp, server, password, onBadCertificate);
        }

        try {
          return await open();
        } on Object {
          // NAS costuma usar certificado próprio, que o sistema não reconhece: vale a identidade que a pessoa
          // confirmou, como no SSH. A senha ainda não foi enviada.
          final fingerprint = seen;
          if (fingerprint == null) rethrow;
          if (!await checkHostKey(fingerprint)) throw FileSystemException(currentL10n.networkFtpCertUntrusted);
          trusted = fingerprint;
          return await open();
        }
      case RemoteKind.smb:
        final smb = await SmbConnect.connectAuth(
          host: server.host,
          username: server.user,
          password: password,
          domain: server.domain,
        );
        return _Smb(smb);
    }
  }
}

/// Identidade de um servidor FTPS, no formato que a pessoa confere na primeira conexão.
String certFingerprint(X509Certificate cert) =>
    'TLS SHA256:${sha256.convert(cert.der).bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(':')}';

class _Ftp implements RemoteFs, RangeReader {
  _Ftp(this._ftp, this._server, this._password, this._onBadCertificate);
  final bool Function(X509Certificate) _onBadCertificate;
  final RemoteServer _server;
  final String _password;
  final FTPConnect _ftp;
  String? _cwd;

  @override
  Future<List<RemoteEntry>> list(String path) async {
    await _cd(path);
    final entries = await _ftp.listDirectoryContent();
    return [
      for (final e in entries)
        if (e.name != '.' && e.name != '..')
          RemoteEntry(
            path: remoteJoin(path, e.name),
            isDir: e.type == FTPEntryType.dir,
            size: e.size ?? 0,
            modified: e.modifyTime,
          ),
    ];
  }

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) async {
    if (resume && await _direct(entry, localDir, onBytes)) return;
    await _cd(remoteParent(entry.path));
    final target = resume ? joinPath(localDir, entry.name) : await uniquePath(localDir, entry.name);
    try {
      final ok = await _transfer(onBytes, (p) => _ftp.downloadFile(entry.name, File(target), onProgress: p));
      if (!ok) throw FileSystemException(currentL10n.networkDownloadIncomplete, entry.path);
    } on Object {
      if (!resume) await File(target).delete().catchError((_) => File(target)); // não deixa o parcial para trás
      rethrow;
    }
  }

  /// Baixa pela nossa leitura (ftp_range.dart), que continua do meio e grava no ritmo da rede; a biblioteca junta na
  /// memória o que o disco ainda não gravou. Falso = o servidor não aceitou esse jeito e nada foi gravado.
  Future<bool> _direct(RemoteEntry entry, String localDir, OnBytes? onBytes) async {
    var opened = false;
    try {
      await saveRemote(
        entry,
        localDir,
        resume: true,
        onBytes: onBytes,
        open: (offset) async {
          // Até o servidor fechar, e não até o tamanho da lista: se o arquivo cresceu, quem chamou percebe.
          final data = await readRange(entry, offset, 1 << 62);
          opened = true;
          return (data, offset);
        },
      );
      return true;
    } on Object {
      if (opened) rethrow;
      return false;
    }
  }

  @override
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end) =>
      ftpRange(_server, _password, entry.path, start, end, onBadCertificate: _onBadCertificate);

  /// Entra em [path] ou lança: com a pasta errada, excluir "foto.jpg" apagaria a de outra pasta.
  Future<void> _cd(String path) async {
    if (_cwd == path) return; // cada comando custa ~300 ms na biblioteca
    _cwd = null;
    if (!await _ftp.changeDirectory(path)) throw FileSystemException(currentL10n.networkFolderInaccessible, path);
    _cwd = path;
  }

  /// A biblioteca ignora erros lançados no progresso e não tem cancelar: guarda o socket de dados e o
  /// derruba quando [onBytes] lança.
  Future<bool> _transfer(OnBytes? onBytes, Future<bool> Function(void Function(double, int, int)? p) run) async {
    if (onBytes == null) return run(null);
    Socket? data;
    Object? stop;
    var seen = 0;
    void progress(double _, int total, int _) {
      if (stop != null) return;
      try {
        onBytes(total - seen);
        seen = total;
      } on Object catch (e) {
        stop = e;
        data?.destroy();
      }
    }

    try {
      final ok = await IOOverrides.runZoned(
        () => run(progress),
        socketConnect: (host, port, {sourceAddress, sourcePort = 0, timeout}) async {
          final socket = await Zone.root.run(
            () => Socket.connect(host, port, sourceAddress: sourceAddress, sourcePort: sourcePort, timeout: timeout),
          );
          return data = socket;
        },
      );
      if (stop != null) throw stop!;
      return ok;
    } on Object {
      if (stop != null) throw stop!;
      rethrow;
    }
  }

  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) async {
    await uploadViaPart(this, remoteDir, name ?? baseName(localFile), (part) async {
      await _cd(remoteDir);
      if (!await _transfer(onBytes, (p) => _ftp.uploadFile(File(localFile), sRemoteName: part, onProgress: p))) {
        throw FileSystemException(currentL10n.networkUploadFailed, localFile);
      }
    });
  }

  @override
  Future<void> mkdir(String path) async {
    await _cd(remoteParent(path));
    if (!await _ftp.makeDirectory(baseName(path))) throw FileSystemException(currentL10n.networkMkdirFailed, path);
  }

  @override
  Future<void> delete(RemoteEntry entry) async {
    await _cd(remoteParent(entry.path));
    if (entry.isDir) _cwd = null; // a exclusão anda pelas pastas; se falhar no meio, não volta para cá
    final ok = entry.isDir ? await _ftp.deleteDirectory(entry.name) : await _ftp.deleteFile(entry.name);
    if (!ok) throw FileSystemException(currentL10n.networkDeleteFailed, entry.path);
  }

  @override
  Future<void> rename(RemoteEntry entry, String newName) async {
    await _cd(remoteParent(entry.path));
    if (!await _ftp.rename(entry.name, newName)) throw FileSystemException(currentL10n.networkRenameFailed, entry.path);
  }

  @override
  Future<void> close() => _ftp.disconnect();
}

class _Smb implements RemoteFs, RangeReader {
  _Smb(this._smb);
  final SmbConnect _smb;

  RemoteEntry _entry(SmbFile f) => RemoteEntry(
    path: f.path,
    isDir: f.isDirectory(),
    size: f.size,
    modified: f.lastModified > 0 ? DateTime.fromMillisecondsSinceEpoch(f.lastModified) : null,
  );

  @override
  Future<List<RemoteEntry>> list(String path) async {
    // Na raiz, as "pastas" são os compartilhamentos do servidor.
    final files = path == '/' ? await _smb.listShares() : await _smb.listFiles(await _smb.file(path));
    return [
      for (final f in files)
        if (!f.isHidden() && !f.path.endsWith(r'$') && !f.path.endsWith(r'$/')) _entry(f),
    ];
  }

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) async {
    await saveRemote(
      entry,
      localDir,
      resume: resume,
      onBytes: onBytes,
      // shortcut: recomeça do zero; continuar do meio quando puder ser testado contra um SMB de verdade.
      // A biblioteca reusa o mesmo buffer em todos os pedaços: sem copiar, um disco lento gravaria dados trocados.
      open: (_) async => ((await _smb.openRead(await _smb.file(entry.path))).map(Uint8List.fromList), 0),
    );
  }

  @override
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end) async {
    // O openRead da biblioteca pede 4 KB por vez, lento demais para vídeo; o acesso aleatório pede 64 KB.
    final file = await _smb.open(await _smb.file(entry.path));
    Stream<List<int>> body() async* {
      try {
        await file.setPosition(start);
        for (var left = end - start + 1; left > 0;) {
          final chunk = await file.read(min(left, 0xFFFF));
          yield chunk;
          left -= chunk.length;
        }
      } finally {
        await file.close();
      }
    }

    return body();
  }

  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) async {
    final finalName = name ?? baseName(localFile);
    // No SMB "Foto.jpg" e "foto.jpg" são o mesmo arquivo.
    final exists = (await list(remoteDir)).any((e) => e.name.toLowerCase() == finalName.toLowerCase());
    // shortcut: arquivo novo vai direto no nome final (o parcial é apagado em erro); usar sempre o
    // [uploadViaPart] quando o renomear do SMB for testado contra um servidor de verdade.
    if (!exists) return _write(localFile, remoteJoin(remoteDir, finalName), onBytes);
    await uploadViaPart(this, remoteDir, finalName, (part) async {
      // Regravar pode não truncar: sobraria o fim de um envio interrompido.
      await delete(RemoteEntry(path: remoteJoin(remoteDir, part), isDir: false)).catchError((_) {});
      await _write(localFile, remoteJoin(remoteDir, part), onBytes);
    });
  }

  Future<void> _write(String localFile, String path, OnBytes? onBytes) async {
    final target = RemoteEntry(path: path, isDir: false);
    final sink = await _smb.openWrite(await _smb.createFile(target.path));
    try {
      await sink.addStream(counted(File(localFile).openRead(), onBytes));
      await sink.flush();
      await sink.close();
    } on Object {
      await sink.close().catchError((_) {});
      await delete(target).catchError((_) {});
      rethrow;
    }
  }

  @override
  Future<void> mkdir(String path) => _smb.createFolder(path);

  @override
  Future<void> delete(RemoteEntry entry) async => _smb.delete(await _smb.file(entry.path));

  @override
  Future<void> rename(RemoteEntry entry, String newName) async =>
      _smb.rename(await _smb.file(entry.path), remoteJoin(remoteParent(entry.path), newName));

  @override
  Future<void> close() => _smb.close();
}
