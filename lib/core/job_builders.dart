import 'dart:typed_data';

import 'analysis.dart';
import 'archive_ops.dart';
import 'file_kinds.dart';
import 'jobs.dart';
import 'vault.dart';

// Funções síncronas de nível superior de propósito: a closure enviada ao isolate captura só
// os parâmetros. Criada dentro de um método async da UI, ela poderia levar junto o
// BuildContext/State (não enviáveis) e falhar em tempo de execução.

typedef OnProgress = void Function(int scanned);

Job<String> zipJob(List<String> sources, String zipPath, {String? password}) =>
    Job.start((r) => createZip(sources, zipPath, r, password: password));

Job<String> unzipJob(String zipPath, String destDir, {String? password}) =>
    Job.start((_) => extractZip(zipPath, destDir, password: password));

Job<List<ZipEntryInfo>> listZipJob(String zipPath, {String? password}) =>
    Job.start((_) => listZip(zipPath, password: password));

Job<List<AnalysisItem>> contentSearchJob(String folder, String query, OnProgress p) =>
    Job.start((r) => searchContent(folder, query, r), onProgress: p);

Job<List<AnalysisItem>> breakdownJob(String folder, OnProgress p) =>
    Job.start((r) => folderBreakdown(folder, r), onProgress: p);

Job<List<AnalysisItem>> typesJob(String folder, OnProgress p) =>
    Job.start((r) => typeBreakdown(folder, r), onProgress: p);

Job<List<AnalysisItem>> largeJob(String folder, int minBytes, OnProgress p) =>
    Job.start((r) => largeFiles(folder, minBytes, r), onProgress: p);

Job<List<AnalysisItem>> duplicatesJob(String folder, OnProgress p) =>
    Job.start((r) => findDuplicates(folder, r), onProgress: p);

Job<List<AnalysisItem>> kindJob(String folder, FileKind kind, OnProgress p) =>
    Job.start((r) => filesOfKind(folder, kind, r), onProgress: p);

Job<List<AnalysisItem>> recentJob(String root, int days, OnProgress p) =>
    Job.start((r) => recentFiles(root, days, r), onProgress: p);

Job<List<AnalysisItem>> searchJob(String folder, String query, OnProgress p) =>
    Job.start((r) => searchByName(folder, query, r), onProgress: p);

Job<List<JunkGroup>> junkJob(String root, List<String> tempDirs, OnProgress p) =>
    Job.start((r) => findJunk(root, tempDirs, r), onProgress: p);

Job<Uint8List> createVaultJob(String dir, String password) => Job.start((_) => createVault(dir, password));

Job<Uint8List> unlockVaultJob(String dir, String password) => Job.start((_) => unlockVault(dir, password));

Job<List<VaultItem>> listVaultJob(Uint8List key, String dir) => Job.start((_) => listVault(key, dir));

Job<List<String>> hideJob(Uint8List key, List<String> paths, String dir, OnProgress p) =>
    Job.start((r) => hideInVault(key, paths, dir, r), onProgress: p);

Job<List<String>> restoreJob(Uint8List key, List<String> files, String? destDir) =>
    Job.start((r) => restoreFromVault(key, files, destDir, r));

Job<void> decryptJob(Uint8List key, String file, String out) => Job.start((_) => decryptFromVault(key, file, out));
