import 'dart:io';

import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'remote_fs.dart';

// Sincronização entre uma pasta do aparelho e uma pasta de servidor (SFTP/WebDAV/FTP/SMB).
// shortcut: só copia o que falta do outro lado e nunca sobrescreve nem apaga; arquivo que existe
// nos dois com tamanho diferente vira "conflito" e fica como está. Suficiente para backup de
// fotos/documentos; espelhamento com exclusão exigiria guardar o estado da última sincronização.

enum SyncMode {
  upload,
  download,
  both;

  String get label => switch (this) {
    upload => currentL10n.networkSyncUpload,
    download => currentL10n.networkSyncDownload,
    both => currentL10n.networkSyncBoth,
  };
}

class SyncPlan {
  const SyncPlan(this.upload, this.download, this.conflicts);
  final List<String> upload, download, conflicts; // caminhos relativos com "/"
  bool get isEmpty => upload.isEmpty && download.isEmpty;
}

/// [local] e [remote]: caminho relativo ("a/b.jpg") -> tamanho.
///
/// "a.jpg" e "A.jpg" contam como conflito: em servidores (e no Windows) que não diferenciam, um gravaria sobre o outro.
SyncPlan planSync(Map<String, int> local, Map<String, int> remote, SyncMode mode) {
  final localNames = {for (final p in local.keys) p.toLowerCase()};
  final remoteNames = {for (final p in remote.keys) p.toLowerCase()};
  final up = mode == SyncMode.download
      ? <String>[]
      : [
          for (final p in local.keys)
            if (!remoteNames.contains(p.toLowerCase())) p,
        ];
  final down = mode == SyncMode.upload
      ? <String>[]
      : [
          for (final p in remote.keys)
            if (!localNames.contains(p.toLowerCase())) p,
        ];
  final conflicts = [
    for (final e in local.entries)
      if (remote[e.key] != e.value && remoteNames.contains(e.key.toLowerCase())) e.key,
  ];
  return SyncPlan(up..sort(), down..sort(), conflicts..sort());
}

bool _skip(String name) => name == vaultFolderName || name == '.NexaTrash' || name.endsWith(partSuffix);

Future<Map<String, int>> listLocalTree(String root) async {
  final out = <String, int>{};
  Future<void> walk(String dir, String rel) async {
    await for (final e in Directory(dir).list(followLinks: false)) {
      final name = baseName(e.path);
      if (_skip(name)) continue;
      final r = rel.isEmpty ? name : '$rel/$name';
      if (e is Directory) {
        await walk(e.path, r);
      } else if (e is File) {
        out[r] = await e.length();
      }
    }
  }

  await walk(root, '');
  return out;
}

Future<(Map<String, int>, Set<String>)> listRemoteTree(RemoteFs fs, String root) async {
  final files = <String, int>{}, dirs = <String>{};
  Future<void> walk(String dir, String rel) async {
    for (final e in await fs.list(dir)) {
      // Nome vindo do servidor não pode escapar da pasta local ("..", barras, "C:").
      if (_skip(e.name) || !isSafeRemoteName(e.name)) continue;
      final r = rel.isEmpty ? e.name : '$rel/${e.name}';
      if (e.isDir) {
        dirs.add(r);
        await walk(e.path, r);
      } else {
        files[r] = e.size;
      }
    }
  }

  await walk(root, '');
  return (files, dirs);
}

String _relParent(String rel) => rel.contains('/') ? rel.substring(0, rel.lastIndexOf('/')) : '';

/// Executa o plano. [onProgress] recebe (feitos, total, arquivo atual). Retorna os que falharam.
Future<List<String>> runSync(
  RemoteFs fs,
  String localRoot,
  String remoteRoot,
  SyncPlan plan,
  Set<String> remoteDirs,
  void Function(int done, int total, String current) onProgress,
) async {
  final failed = <String>[];
  final total = plan.upload.length + plan.download.length;
  var done = 0;
  final dirs = {...remoteDirs};
  Future<void> ensureRemoteDir(String rel) async {
    if (rel.isEmpty || dirs.contains(rel)) return;
    await ensureRemoteDir(_relParent(rel));
    await fs.mkdir(remoteJoin(remoteRoot, rel));
    dirs.add(rel);
  }

  for (final rel in plan.upload) {
    onProgress(done, total, rel);
    try {
      final parent = _relParent(rel);
      await ensureRemoteDir(parent);
      await fs.upload(joinPath(localRoot, rel), parent.isEmpty ? remoteRoot : remoteJoin(remoteRoot, parent));
    } on Object {
      failed.add(rel);
    }
    done++;
  }
  for (final rel in plan.download) {
    onProgress(done, total, rel);
    try {
      final parent = _relParent(rel);
      final localDir = parent.isEmpty ? localRoot : joinPath(localRoot, parent.replaceAll('/', Platform.pathSeparator));
      await Directory(localDir).create(recursive: true);
      await fs.download(RemoteEntry(path: remoteJoin(remoteRoot, rel), isDir: false), localDir);
    } on Object {
      failed.add(rel);
    }
    done++;
  }
  onProgress(done, total, '');
  return failed;
}
