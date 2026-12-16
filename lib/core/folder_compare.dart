import 'dart:io';

import 'content_hash.dart' show sameBytes;
import 'fs.dart';
import 'jobs.dart';
import 'transfer.dart';
import '../l10n/l10n.dart';

// Comparar duas pastas do aparelho (ou do PC): o que só existe de um lado, o que tem o mesmo nome e conteúdo
// diferente e o que está igual. Serve para conferir um backup no cartão SD/pendrive/HD externo e para completar
// a cópia que parou no meio. Nunca apaga nem sobrescreve: "copiar o que falta" só cria o que não existe do outro lado.

/// Um arquivo da árvore: caminho relativo com "/" -> tamanho e data.
typedef TreeFile = ({int size, DateTime modified});

/// Arquivos e pastas sob [root], com caminhos relativos ("DCIM/a.jpg"). Não segue links (podem apontar para fora
/// ou formar laços) e pula a lixeira e o cofre do app, que não são conteúdo do usuário.
class FolderTree {
  FolderTree(this.files, this.dirs);
  final Map<String, TreeFile> files;
  final Set<String> dirs;

  static FolderTree scan(String root, [Report? report]) {
    final files = <String, TreeFile>{}, dirs = <String>{};
    var seen = 0;
    void walk(String dir, String rel) {
      final List<FileSystemEntity> list;
      try {
        list = Directory(dir).listSync(followLinks: false);
      } on FileSystemException {
        return; // sem permissão (Android/data, pastas do sistema): fica de fora dos dois lados
      }
      for (final e in list) {
        final name = baseName(e.path);
        if (isNetworkBlockedName(name)) continue;
        final r = rel.isEmpty ? name : '$rel/$name';
        if (e is Directory) {
          dirs.add(r);
          walk(e.path, r);
        } else if (e is File) {
          try {
            final st = e.statSync();
            files[r] = (size: st.size, modified: st.modified);
          } on FileSystemException {
            continue;
          }
        }
        if (++seen % 500 == 0) report?.call(seen);
      }
    }

    walk(root, '');
    report?.call(seen);
    return FolderTree(files, dirs);
  }
}

/// Item que só existe de um lado. [dir]: a pasta inteira falta do outro lado (vem com [files] arquivos dentro).
class OnlyItem {
  const OnlyItem(this.rel, {required this.bytes, this.files = 1, this.dir = false});
  final String rel;
  final int bytes, files;
  final bool dir;
}

/// Arquivo com o mesmo caminho nos dois lados e conteúdo diferente (ou tamanho diferente).
class DiffItem {
  const DiffItem(this.rel, this.a, this.b);
  final String rel;
  final TreeFile a, b;
}

class FolderComparison {
  FolderComparison({
    required this.onlyA,
    required this.onlyB,
    required this.different,
    required this.same,
    required this.sameBytes,
    required this.contentChecked,
    required this.dirsA,
    required this.dirsB,
  });

  /// Só em A / só em B. Uma pasta que falta inteira aparece uma vez só, não arquivo por arquivo.
  final List<OnlyItem> onlyA, onlyB;
  final List<DiffItem> different;
  final int same, sameBytes;

  /// true: os iguais foram conferidos byte a byte. false: só pelo tamanho.
  final bool contentChecked;

  /// Pastas de cada lado: minúsculas -> nome real. "Copiar o que falta" grava na pasta que já existe ("DCIM"), não
  /// numa nova com outra caixa ("dcim") em sistemas que diferenciam (Linux, cartão ext4).
  final Map<String, String> dirsA, dirsB;

  bool get identical => onlyA.isEmpty && onlyB.isEmpty && different.isEmpty;

  static int bytesOf(List<OnlyItem> items) => items.fold(0, (s, e) => s + e.bytes);
  static int filesOf(List<OnlyItem> items) => items.fold(0, (s, e) => s + e.files);
}

/// Compara as árvores. Nomes que só diferem em maiúsculas ("Foto.JPG" e "foto.jpg") contam como o mesmo arquivo:
/// no Android, no Windows e em cartões FAT/exFAT copiar um para o lado do outro gravaria por cima.
///
/// [sameContent]: confere o conteúdo dos pares com o mesmo tamanho (null = só pelo tamanho).
FolderComparison compareTrees(FolderTree a, FolderTree b, {bool Function(String rel, String relB)? sameContent}) {
  final bByLower = {for (final k in b.files.keys) k.toLowerCase(): k};
  final aLower = {for (final k in a.files.keys) k.toLowerCase()};
  final aDirs = {for (final d in a.dirs) d.toLowerCase(): d}, bDirs = {for (final d in b.dirs) d.toLowerCase(): d};
  final different = <DiffItem>[];
  final missingInB = <String>[], missingInA = <String>[];
  var same = 0, sameSize = 0;
  for (final MapEntry(key: rel, value: fa) in a.files.entries) {
    final relB = b.files.containsKey(rel) ? rel : bByLower[rel.toLowerCase()];
    if (relB == null) {
      missingInB.add(rel);
      continue;
    }
    final fb = b.files[relB]!;
    var equal = fa.size == fb.size;
    // Erro de leitura conta como diferente: o usuário vai olhar, em vez de achar que o backup está bom.
    if (equal && sameContent != null) equal = sameContent(rel, relB);
    if (equal) {
      same++;
      sameSize += fa.size;
    } else {
      different.add(DiffItem(rel, fa, fb));
    }
  }
  for (final rel in b.files.keys) {
    if (!aLower.contains(rel.toLowerCase())) missingInA.add(rel);
  }
  different.sort((x, y) => x.rel.toLowerCase().compareTo(y.rel.toLowerCase()));
  return FolderComparison(
    onlyA: _collapse(missingInB, a.files, bDirs.keys.toSet()),
    onlyB: _collapse(missingInA, b.files, aDirs.keys.toSet()),
    different: different,
    same: same,
    sameBytes: sameSize,
    contentChecked: sameContent != null,
    dirsA: aDirs,
    dirsB: bDirs,
  );
}

/// Junta os arquivos que faltam do outro lado na pasta mais alta que também falta lá ("Viagem/" em vez de 300 fotos).
/// [otherDirs]: pastas do outro lado, em minúsculas.
List<OnlyItem> _collapse(List<String> missing, Map<String, TreeFile> files, Set<String> otherDirs) {
  final groups = <String, (int, int)>{}; // pasta que falta -> (arquivos, bytes)
  final loose = <OnlyItem>[];
  for (final rel in missing) {
    final parts = rel.split('/');
    String? top;
    for (var i = 1; i < parts.length; i++) {
      final dir = parts.sublist(0, i).join('/');
      if (!otherDirs.contains(dir.toLowerCase())) {
        top = dir;
        break;
      }
    }
    final size = files[rel]!.size;
    if (top == null) {
      loose.add(OnlyItem(rel, bytes: size));
    } else {
      final (n, bytes) = groups[top] ?? (0, 0);
      groups[top] = (n + 1, bytes + size);
    }
  }
  return [
    for (final MapEntry(key: rel, value: (n, bytes)) in groups.entries)
      OnlyItem(rel, bytes: bytes, files: n, dir: true),
    ...loose,
  ]..sort((x, y) => x.rel.toLowerCase().compareTo(y.rel.toLowerCase()));
}

String _abs(String root, String rel) => rel.split('/').fold(root, joinPath);

/// Lê as duas pastas e compara, num isolate. [deep]: confere byte a byte os arquivos com o mesmo tamanho (lê os
/// dois inteiros; num backup de fotos é o que garante que a cópia não está corrompida).
FolderComparison compareFolders(String a, String b, {bool deep = false, Report? report}) {
  var base = 0;
  final ta = FolderTree.scan(a, (n) => report?.call(n));
  base = ta.files.length + ta.dirs.length;
  final tb = FolderTree.scan(b, (n) => report?.call(base + n));
  return compareTrees(ta, tb, sameContent: deep ? (relA, relB) => sameBytes(_abs(a, relA), _abs(b, relB)) : null);
}

Job<FolderComparison> compareFoldersJob(String a, String b, {bool deep = false, void Function(int)? onProgress}) =>
    Job.start(
      (r) => compareFolders(a, b, deep: deep, report: r),
      onProgress: onProgress,
    );

/// Destinos para copiar [items] (só de um lado) de [from] para [to]: pasta de destino -> origens. Cada item vai para
/// a pasta correspondente do outro lado, que já existe (é por isso que ele não foi juntado num item acima).
/// [toDirs]: pastas de [to] (minúsculas -> nome real), de [FolderComparison.dirsA]/[FolderComparison.dirsB].
Map<String, List<String>> copyPlan(List<OnlyItem> items, String from, String to, Map<String, String> toDirs) {
  final plan = <String, List<String>>{};
  for (final item in items) {
    final i = item.rel.lastIndexOf('/');
    final parentRel = i < 0 ? '' : item.rel.substring(0, i);
    final target = parentRel.isEmpty ? to : _abs(to, toDirs[parentRel.toLowerCase()] ?? parentRel);
    (plan[target] ??= []).add(_abs(from, item.rel));
  }
  return plan;
}

/// "Copiar o que falta": várias cópias (uma por pasta de destino) num cartão de progresso só. Conflito que surgir
/// no meio (alguém criou o arquivo depois da comparação) é pulado, nunca substituído.
class CopyMissingTask extends TransferTask {
  CopyMissingTask(this.plan, {required String to})
    : super(sources: [for (final s in plan.values) ...s], targetDir: to, move: false, policy: ConflictPolicy.skip);

  final Map<String, List<String>> plan;
  TransferTask? _inner;

  @override
  List<String> get touched => [
    for (final MapEntry(key: dir, value: sources) in plan.entries)
      for (final s in sources) joinPath(dir, baseName(s)),
  ];

  @override
  void cancel() {
    super.cancel();
    _inner?.cancel();
  }

  @override
  Future<void> run() async {
    try {
      for (final s in sources) {
        totalBytes += (await measure(s)).$1;
      }
      startRunning();
      var baseBytes = 0, baseFiles = 0;
      for (final MapEntry(key: dir, value: group) in plan.entries) {
        if (cancelRequested) break;
        // A pasta existia na comparação, mas pode ter sido apagada ou renomeada desde então.
        if (!await Directory(dir).exists()) {
          errors.add(currentL10n.compareTargetGone(dir));
          continue;
        }
        final inner = _inner = TransferTask(sources: group, targetDir: dir, move: false, policy: ConflictPolicy.skip);
        void follow() {
          doneBytes = baseBytes + inner.doneBytes;
          doneFiles = baseFiles + inner.doneFiles;
          current = inner.current;
          tick();
        }

        inner.addListener(follow);
        await inner.run();
        inner.removeListener(follow);
        errors.addAll(inner.errors);
        baseBytes += inner.totalBytes;
        baseFiles += inner.doneFiles;
        doneBytes = baseBytes;
        doneFiles = baseFiles;
      }
      _inner = null;
      state = cancelRequested ? TransferState.cancelled : TransferState.done;
    } on Object catch (e) {
      errors.add(e is FileSystemException ? '${e.message}: ${e.path ?? ''}' : '$e');
      state = TransferState.failed;
    }
    tick(force: true);
  }
}
