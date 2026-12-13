import 'dart:io';

import 'package:ftpconnect/ftpconnect.dart';
import 'package:smb_connect/smb_connect.dart';

import '../core/app_state.dart';
import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'drive_fs.dart';
import 'google_auth.dart';
import 's3_fs.dart';
import 'server_passwords.dart';
import 'sftp_webdav.dart';

class RemoteEntry {
  const RemoteEntry({required this.path, required this.isDir, this.size = 0, this.modified});
  final String path;
  final bool isDir;
  final int size;
  final DateTime? modified;
  String get name => baseName(path);
}

String remoteJoin(String dir, String name) => dir.endsWith('/') ? '$dir$name' : '$dir/$name';

String remoteParent(String path) {
  final i = path.lastIndexOf('/');
  return i <= 0 ? '/' : path.substring(0, i);
}

/// Operações comuns a FTP e SMB. Caminhos remotos sempre com "/".
abstract class RemoteFs {
  Future<List<RemoteEntry>> list(String path);
  Future<void> download(RemoteEntry entry, String localDir);
  Future<void> upload(String localFile, String remoteDir);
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
      case RemoteKind.ftp:
        final ftp = FTPConnect(
          server.host,
          port: server.port,
          user: server.user.isEmpty ? 'anonymous' : server.user,
          pass: password,
          timeout: 20,
          securityType: SecurityType.values.byName(server.ftpSecurity),
        )..transferMode = server.ftpActive ? TransferMode.active : TransferMode.passive;
        if (!await ftp.connect()) throw SocketException(currentL10n.networkFtpLoginFailed);
        return _Ftp(ftp);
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

class _Ftp implements RemoteFs {
  _Ftp(this._ftp);
  final FTPConnect _ftp;

  @override
  Future<List<RemoteEntry>> list(String path) async {
    if (!await _ftp.changeDirectory(path)) throw FileSystemException(currentL10n.networkFolderInaccessible, path);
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
  Future<void> download(RemoteEntry entry, String localDir) async {
    await _ftp.changeDirectory(remoteParent(entry.path));
    final target = await uniquePath(localDir, entry.name);
    if (!await _ftp.downloadFile(entry.name, File(target))) {
      await File(target).delete().catchError((_) => File(target)); // não deixa o parcial para trás
      throw FileSystemException(currentL10n.networkDownloadFailed, entry.path);
    }
  }

  @override
  Future<void> upload(String localFile, String remoteDir) async {
    await _ftp.changeDirectory(remoteDir);
    if (!await _ftp.uploadFile(File(localFile), sRemoteName: baseName(localFile))) {
      throw FileSystemException(currentL10n.networkUploadFailed, localFile);
    }
  }

  @override
  Future<void> mkdir(String path) async {
    await _ftp.changeDirectory(remoteParent(path));
    if (!await _ftp.makeDirectory(baseName(path))) throw FileSystemException(currentL10n.networkMkdirFailed, path);
  }

  @override
  Future<void> delete(RemoteEntry entry) async {
    await _ftp.changeDirectory(remoteParent(entry.path));
    final ok = entry.isDir ? await _ftp.deleteDirectory(entry.name) : await _ftp.deleteFile(entry.name);
    if (!ok) throw FileSystemException(currentL10n.networkDeleteFailed, entry.path);
  }

  @override
  Future<void> rename(RemoteEntry entry, String newName) async {
    await _ftp.changeDirectory(remoteParent(entry.path));
    if (!await _ftp.rename(entry.name, newName)) throw FileSystemException(currentL10n.networkRenameFailed, entry.path);
  }

  @override
  Future<void> close() => _ftp.disconnect();
}

class _Smb implements RemoteFs {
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
  Future<void> download(RemoteEntry entry, String localDir) async {
    await saveStream(localDir, entry.name, await _smb.openRead(await _smb.file(entry.path)));
  }

  @override
  Future<void> upload(String localFile, String remoteDir) async {
    final remote = await _smb.createFile(remoteJoin(remoteDir, baseName(localFile)));
    final sink = await _smb.openWrite(remote);
    try {
      await sink.addStream(File(localFile).openRead());
      await sink.flush();
    } finally {
      await sink.close();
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
