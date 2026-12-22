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
  FolderTree(this.files, this.dirs, [this.unreadable = const {}]);
  final Map<String, TreeFile> files;
  final Set<String> dirs;

  /// Subpastas que não deu para ler (Android/data, pastas do sistema): o que estiver sob elas fica de fora dos dois
  /// lados, senão o outro lado mostraria tudo ali como "só em B".
  final Set<String> unreadable;

  /// Lança uma mensagem se não der para ler [root]: cartão/pendrive removido não pode parecer uma pasta vazia (a tela
  /// ofereceria copiar tudo).
  static FolderTree scan(String root, [Report? report]) {
    final files = <String, TreeFile>{}, dirs = <String>{}, unreadable = <String>{};
    var seen = 0;
    void walk(String dir, String rel) {
      final List<FileSystemEntity> list;
      try {
        list = Directory(dir).listSync(followLinks: false);
      } on FileSystemException {
        if (rel.isEmpty) throw currentL10n.compareUnreadable(root);
        unreadable.add(rel);
        return;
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
    return FolderTree(files, dirs, unreadable);
  }
}

/// Item que só existe de um lado. [dir]: a pasta inteira falta do outro lado (vem com [files] arquivos dentro).
class OnlyItem {
  const OnlyItem(this.rel, {required this.bytes, this.files = 1, this.dir = false});
  final String rel;
  final int bytes, files;
  final bool dir;
}

/// Arquivo com o mesmo caminho nos dois lados e conteúdo diferente (ou tamanho diferente). [a] ou [b] null: desse
/// lado o nome é uma pasta (arquivo de um lado e pasta do outro não dá para copiar nenhum dos dois).
class DiffItem {
  const DiffItem(this.rel, this.a, this.b);
  final String rel;
  final TreeFile? a, b;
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
/// [sameContent]: confere o conteúdo dos pares com o mesmo tamanho (null = só pelo tamanho); [onContent] recebe
/// quantos desses pares já foram conferidos, de quantos.
FolderComparison compareTrees(
  FolderTree a,
  FolderTree b, {
  bool Function(String rel, String relB)? sameContent,
  void Function(int done, int total)? onContent,
}) {
  final aDirs = {for (final d in a.dirs) d.toLowerCase(): d}, bDirs = {for (final d in b.dirs) d.toLowerCase(): d};
  // Mesmo nome, arquivo de um lado e pasta do outro: vai para "diferentes" e o que há dentro da pasta fica de fora.
  final clash = {
    for (final k in a.files.keys)
      if (bDirs.containsKey(k.toLowerCase())) k.toLowerCase(),
    for (final k in b.files.keys)
      if (aDirs.containsKey(k.toLowerCase())) k.toLowerCase(),
  };
  final unreadable = {
    for (final d in [...a.unreadable, ...b.unreadable]) d.toLowerCase(),
  };
  bool skip(String lower) => unreadable.contains(lower) || _under(lower, unreadable) || _under(lower, clash);
  Map<String, TreeFile> keep(FolderTree t) => {
    for (final MapEntry(:key, :value) in t.files.entries)
      if (!skip(key.toLowerCase())) key: value,
  };
  final aFiles = keep(a), bFiles = keep(b);
  final bByLower = {for (final k in bFiles.keys) k.toLowerCase(): k};
  final aLower = {for (final k in aFiles.keys) k.toLowerCase()};
  final different = [
    for (final MapEntry(:key, :value) in aFiles.entries)
      if (clash.contains(key.toLowerCase())) DiffItem(key, value, null),
    for (final MapEntry(:key, :value) in bFiles.entries)
      if (clash.contains(key.toLowerCase())) DiffItem(key, null, value),
  ];
  final missingInB = <String>[], missingInA = <String>[], pairs = <(String, String)>[];
  for (final rel in aFiles.keys) {
    if (clash.contains(rel.toLowerCase())) continue;
    final relB = bFiles.containsKey(rel) ? rel : bByLower[rel.toLowerCase()];
    relB == null ? missingInB.add(rel) : pairs.add((rel, relB));
  }
  for (final rel in bFiles.keys) {
    final lower = rel.toLowerCase();
    if (!clash.contains(lower) && !aLower.contains(lower)) missingInA.add(rel);
  }
  final toCheck = sameContent == null ? 0 : pairs.where((p) => aFiles[p.$1]!.size == bFiles[p.$2]!.size).length;
  var same = 0, sameSize = 0, checked = 0;
  for (final (rel, relB) in pairs) {
    final fa = aFiles[rel]!, fb = bFiles[relB]!;
    var equal = fa.size == fb.size;
    // Erro de leitura conta como diferente: o usuário vai olhar, em vez de achar que o backup está bom.
    if (equal && sameContent != null) {
      equal = sameContent(rel, relB);
      onContent?.call(++checked, toCheck);
    }
    if (equal) {
      same++;
      sameSize += fa.size;
    } else {
      different.add(DiffItem(rel, fa, fb));
    }
  }
  different.sort((x, y) => compareNames(x.rel, y.rel));
  return FolderComparison(
    onlyA: _collapse(missingInB, aFiles, bDirs.keys.toSet()),
    onlyB: _collapse(missingInA, bFiles, aDirs.keys.toSet()),
    different: different,
    same: same,
    sameBytes: sameSize,
    contentChecked: sameContent != null,
    dirsA: aDirs,
    dirsB: bDirs,
  );
}

/// [lower] está dentro de alguma pasta de [dirs] (tudo em minúsculas)?
bool _under(String lower, Set<String> dirs) {
  if (dirs.isEmpty) return false;
  for (var i = lower.indexOf('/'); i >= 0; i = lower.indexOf('/', i + 1)) {
    if (dirs.contains(lower.substring(0, i))) return true;
  }
  return false;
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
  ]..sort((x, y) => compareNames(x.rel, y.rel));
}

String _abs(String root, String rel) => rel.split('/').fold(root, joinPath);

/// Lê as duas pastas e compara, num isolate. [deep]: confere byte a byte os arquivos com o mesmo tamanho (lê os
/// dois inteiros; num backup de fotos é o que garante que a cópia não está corrompida).
FolderComparison compareFolders(String a, String b, {bool deep = false, Report? report}) {
  var base = 0;
  final ta = FolderTree.scan(a, (n) => report?.call(n));
  base = ta.files.length + ta.dirs.length;
  final tb = FolderTree.scan(b, (n) => report?.call(base + n));
  return compareTrees(
    ta,
    tb,
    sameContent: deep ? (relA, relB) => sameBytes(_abs(a, relA), _abs(b, relB)) : null,
    onContent: (done, total) => report?.call(_packContent(done, total)),
  );
}

// O Job só leva um inteiro de andamento: na conferência byte a byte ele vai negativo, com feitos e total juntos.
const _pairsBase = 1 << 31;
int _packContent(int done, int total) => -(done * _pairsBase + total) - 1;

/// Andamento recebido de [compareFoldersJob]: null enquanto lê as pastas (o número é de itens vistos), ou quantos
/// pares de arquivos já foram conferidos byte a byte, de quantos.
({int done, int total})? contentProgress(int n) =>
    n >= 0 ? null : (done: (-n - 1) ~/ _pairsBase, total: (-n - 1) % _pairsBase);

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

  // O plano é por pasta de destino: se algo mudou de lugar enquanto esperava, a própria cópia avisa.
  @override
  void relocate(Map<String, String> moves) {}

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
        await checkpoint();
        if (cancelRequested) break;
        final inner = _inner = TransferTask(sources: group, targetDir: dir, move: false, policy: ConflictPolicy.skip)
          ..partOf(this);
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
