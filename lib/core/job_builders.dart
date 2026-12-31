import 'dart:io';

import 'dart:typed_data';

import 'analysis.dart';
import 'archive_multi.dart';
import 'archive_ops.dart';
import 'jobs.dart';
import 'merge_dir.dart';
import 'search_filter.dart';
import 'vault.dart';

// Funções síncronas de nível superior de propósito: a closure enviada ao isolate captura só
// os parâmetros. Criada dentro de um método async da UI, ela poderia levar junto o
// BuildContext/State (não enviáveis) e falhar em tempo de execução.

typedef OnProgress = void Function(int scanned);

Job<String> packJob(
  List<String> sources,
  String outPath,
  PackFormat format, {
  String? password,
  PackLevel level = PackLevel.normal,
}) => format == PackFormat.zip
    ? Job.start((r) => createZip(sources, outPath, r, password: password, level: level.deflate), graceful: true)
    : Job.start((r) => createMulti(sources, outPath, format, r, password: password), graceful: true);

Job<String> zipJob(List<String> sources, String zipPath, {String? password}) =>
    packJob(sources, zipPath, PackFormat.zip, password: password);

/// Extrai ZIP, 7z, RAR, TAR ou GZ (o formato vem da extensão).
/// [only]: só essas entradas (caminhos dentro do compactado; pastas levam o conteúdo).
Job<String> unzipJob(String path, String destDir, {String? password, int? maxBytes, Set<String>? only}) =>
    isZipPath(path)
    ? Job.start((_) => extractZip(path, destDir, password: password, maxBytes: maxBytes, only: only), graceful: true)
    : Job.start(
        (r) => extractMulti(path, destDir, r, password: password, maxBytes: maxBytes, only: only),
        graceful: true,
      );

Job<List<ZipEntryInfo>> listZipJob(String path, {String? password}) => isZipPath(path)
    ? Job.start((_) => listZip(path, password: password))
    : Job.start((_) => listMulti(path, password: password));

Job<List<AnalysisItem>> contentSearchJob(String folder, String query, OnProgress p) =>
    Job.start((r) => searchContent(folder, query, r), onProgress: p);

Job<List<AnalysisItem>> searchJob(
  String folder,
  String query,
  OnProgress p, {
  SearchFilter filter = const SearchFilter(),
}) => Job.start((r) => searchByName(folder, query, r, filter: filter), onProgress: p);

Job<(int, int, int)> treeStatsJob(List<String> paths) => Job.start((r) => treeStats(paths, r));

/// Sem índice: percorre [root] no disco (com índice, ver [junkQuery]).
Job<List<JunkGroup>> junkJob(String root, List<String> tempDirs, Set<String> installed, OnProgress p) =>
    Job.start((r) => findJunk(root, tempDirs, r, installed: installed), onProgress: p);

Job<Uint8List> createVaultJob(String dir, String password) => Job.start((_) => createVault(dir, password));

Job<void> changeVaultPasswordJob(String dir, String old, String password) =>
    Job.start((_) => changeVaultPassword(dir, old, password));

Job<Uint8List> unlockVaultJob(String dir, String password) => Job.start((_) => unlockVault(dir, password));

Job<List<VaultItem>> listVaultJob(Uint8List key, String dir) => Job.start((_) => listVault(key, dir));

Job<List<String>> hideJob(Uint8List key, List<String> paths, String dir, OnProgress p) =>
    Job.start((r) => hideInVault(key, paths, dir, r), onProgress: p);

Job<List<String>> restoreJob(Uint8List key, List<String> files, String? destDir) =>
    Job.start((r) => restoreFromVault(key, files, destDir, r));

Job<void> absorbVaultJob(
  Uint8List key,
  String vaultDir,
  String item,
  String openedDir,
  String name,
  DateTime modified,
  int size,
) => Job.start((_) => absorbIntoVault(key, vaultDir, item, openedDir, name, modified, size));

Job<void> decryptJob(Uint8List key, String file, String out) => Job.start((_) => decryptFromVault(key, file, out));

/// Apaga uma pasta contando os arquivos. O erro volta como valor: do outro isolate só chegaria o texto dele.
Job<FileSystemException?> deleteDirJob(String path, void Function(int done) onProgress) => Job.start((report) {
  try {
    deleteDir(path, report);
    return null;
  } on FileSystemException catch (e) {
    return e;
  }
}, onProgress: onProgress);
