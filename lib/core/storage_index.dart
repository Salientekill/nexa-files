import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'analysis.dart';
import 'file_kinds.dart';
import 'name_query.dart';
import 'fs.dart';
import 'jobs.dart';
import 'search_filter.dart';
import '../l10n/l10n.dart';

// Índice único do armazenamento: uma varredura paralela alimenta mapa, relatório, grandes, tipos,
// recentes, duplicados e busca. Fica salvo por raiz e é atualizado só onde as pastas mudaram.

/// Versão do arquivo salvo; mude ao alterar o layout binário (arquivos antigos são descartados).
const indexFormatVersion = 1;
const _magic = 0x5849584E; // "NXIX"

/// Pastas mais rasas que isto viram tarefas separadas no grupo de isolates (divide as grandes).
const _splitDepth = 5;

const _fNomedia = 1; // a pasta tem .nomedia
const _fUnlisted = 2; // há itens fora do índice: links, pastas puladas ou pasta sem acesso

typedef ScanProgress = void Function(int files, String dir);

/// Arquivos de uma pasta em listas paralelas compactas: nenhum objeto por arquivo. Os nomes ficam
/// concatenados numa única String, com [ends] marcando onde cada um termina.
class DirFiles {
  const DirFiles(this.names, this.ends, this.sizes, this.mtimes, this.kinds);

  static final empty = DirFiles('', Uint32List(0), Int64List(0), Int64List(0), Uint8List(0));

  final String names;
  final Uint32List ends;
  final Int64List sizes;
  final Int64List mtimes; // ms desde a época
  final Uint8List kinds; // FileKind.index

  int get length => sizes.length;
  String name(int i) => names.substring(i == 0 ? 0 : ends[i - 1], ends[i]);

  bool sameAs(DirFiles o) {
    if (length != o.length || names != o.names) return false;
    for (var i = 0; i < length; i++) {
      if (ends[i] != o.ends[i] || sizes[i] != o.sizes[i] || mtimes[i] != o.mtimes[i]) return false;
    }
    return true;
  }
}

/// Uma pasta do índice. Os totais já incluem as subpastas; nós são imutáveis (a atualização
/// incremental cria nós novos só no caminho do que mudou).
class IndexDir {
  IndexDir(this.name, this.mtime, this.flags, this.files, this.dirs) : kindSizes = Int64List(FileKind.values.length) {
    var s = 0, f = files.length, d = dirs.length, n = 0;
    for (var i = 0; i < files.length; i++) {
      s += files.sizes[i];
      kindSizes[files.kinds[i]] += files.sizes[i];
      n = max(n, files.mtimes[i]);
    }
    for (final c in dirs) {
      s += c.size;
      f += c.fileCount;
      d += c.dirCount;
      n = max(n, c.newest);
      for (var k = 0; k < kindSizes.length; k++) {
        kindSizes[k] += c.kindSizes[k];
      }
    }
    size = s;
    fileCount = f;
    dirCount = d;
    newest = n;
  }

  final String name; // na raiz, o caminho completo
  final int mtime; // mtime da própria pasta (muda quando entradas entram/saem/são renomeadas)
  final int flags;
  final DirFiles files;
  final List<IndexDir> dirs;
  final Int64List kindSizes;
  late final int size, fileCount, dirCount, newest;

  bool get hasNomedia => flags & _fNomedia != 0;
  bool get hasUnlisted => flags & _fUnlisted != 0;

  IndexDir withDirs(List<IndexDir> dirs) => IndexDir(name, mtime, flags, files, dirs);
}

/// Menores que isto ficam fora dos duplicados: num celular com um milhão de arquivos seriam centenas de milhares
/// de arquivos abertos para quase nada de espaço.
const dupeMinBytes = 64 * 1024;

class StorageIndex {
  const StorageIndex(this.root, this.tree, this.scannedAt);
  final String root;
  final IndexDir tree;
  final DateTime scannedAt;

  bool covers(String path) => isWithin(root, path);

  /// Nó de [path], ou null se não estiver no índice.
  IndexDir? nodeAt(String path) {
    if (!covers(path)) return null;
    var node = tree;
    final rel = path.length > root.length ? path.substring(root.length) : '';
    for (final part in rel.split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty)) {
      final next =
          node.dirs.where((d) => d.name == part).firstOrNull ??
          (Platform.isWindows ? node.dirs.where((d) => d.name.toLowerCase() == part.toLowerCase()).firstOrNull : null);
      if (next == null) return null;
      node = next;
    }
    return node;
  }

  /// Itens imediatos de [path] (pastas com o total recursivo), maiores primeiro.
  List<AnalysisItem> children(String path) {
    final node = nodeAt(path);
    if (node == null) return const [];
    return [
      for (final d in node.dirs)
        AnalysisItem(
          path: joinPath(path, d.name),
          size: d.size,
          isDir: true,
          count: d.fileCount,
          modified: _date(d.newest),
        ),
      for (var i = 0; i < node.files.length; i++) _item(node, path, i),
    ]..sort((a, b) => b.size.compareTo(a.size));
  }

  Map<FileKind, int> sizeByKind(String path) {
    final node = nodeAt(path);
    if (node == null) return const {};
    return {
      for (final k in FileKind.values)
        if (node.kindSizes[k.index] > 0) k: node.kindSizes[k.index],
    };
  }

  /// Os [limit] maiores arquivos com pelo menos [minBytes], maiores primeiro.
  FileHits largest(String path, {int limit = 1000, int minBytes = 0}) {
    final out = HitsBuilder();
    _files(path, (d, dirPath, i) {
      if (d.files.sizes[i] >= minBytes) out.add(d, dirPath, i);
    });
    return out.done(FileHits.bySize, limit);
  }

  /// Arquivos de uma categoria, mais novos primeiro. [skipNomedia]: como as galerias, pula pastas
  /// com .nomedia (e as subpastas).
  /// [skipStickers]: pula pastas de figurinhas ("WhatsApp Stickers", "Telegram Stickers"…).
  FileHits filesOfKind(String path, FileKind kind, {bool skipNomedia = false, bool skipStickers = false}) {
    final start = nodeAt(path);
    if (start == null || (skipNomedia && start.hasNomedia)) return FileHits.none;
    bool enter(IndexDir d) =>
        !(skipNomedia && d.hasNomedia) && !(skipStickers && d.name.toLowerCase().contains('sticker'));
    final out = HitsBuilder();
    _visit(start, path, (d, dirPath) {
      for (var i = 0; i < d.files.length; i++) {
        if (d.files.kinds[i] == kind.index) out.add(d, dirPath, i);
      }
    }, skipNomedia || skipStickers ? enter : null);
    return out.done(FileHits.newest);
  }

  /// Alterados nos últimos [days] dias, mais novos primeiro. Ignora ocultos e dados internos de
  /// apps (Android/), que mudam o tempo todo e não interessam a quem procura "o que eu mexi".
  FileHits recent(String path, int days, {int? limit, DateTime? now}) {
    final start = nodeAt(path);
    if (start == null) return FileHits.none;
    final cutoff = (now ?? DateTime.now()).subtract(Duration(days: days)).millisecondsSinceEpoch;
    final out = HitsBuilder();
    _visit(start, path, (d, dirPath) {
      if (d.newest <= cutoff) return;
      for (var i = 0; i < d.files.length; i++) {
        if (d.files.mtimes[i] > cutoff && !d.files.name(i).startsWith('.')) out.add(d, dirPath, i);
      }
    }, (d) => d.newest > cutoff && !d.name.startsWith('.') && d.name.toLowerCase() != 'android');
    return out.done(FileHits.newest, limit);
  }

  /// Arquivos sem alteração há mais de [days] dias, mais antigos primeiro.
  FileHits olderThan(String path, int days, {DateTime? now}) {
    final cutoff = (now ?? DateTime.now()).subtract(Duration(days: days)).millisecondsSinceEpoch;
    final out = HitsBuilder();
    _files(path, (d, dirPath, i) {
      if (d.files.mtimes[i] < cutoff) out.add(d, dirPath, i);
    });
    return out.done((h, a, b) => h.mtime(a).compareTo(h.mtime(b)));
  }

  /// Candidatos a duplicado: grupos de arquivos (de pelo menos [minBytes]) com o mesmo tamanho. Só eles são lidos
  /// para calcular o hash.
  List<List<AnalysisItem>> sizeGroups(String path, {int minBytes = 1}) {
    final count = <int, int>{};
    _files(path, (d, _, i) {
      final s = d.files.sizes[i];
      if (s >= minBytes) count[s] = (count[s] ?? 0) + 1;
    });
    final groups = <int, List<AnalysisItem>>{};
    _files(path, (d, dirPath, i) {
      final s = d.files.sizes[i];
      if (s >= minBytes && count[s]! > 1) (groups[s] ??= []).add(_item(d, dirPath, i));
    });
    return groups.values.toList();
  }

  /// Busca por nome (sem diferenciar maiúsculas), como [searchByName], mas sem tocar no disco.
  List<AnalysisItem> search(
    String path,
    String query, {
    SearchFilter filter = const SearchFilter(),
    int limit = 3000,
    DateTime? now,
  }) {
    final start = nodeAt(path);
    if (start == null) return const [];
    final at = now ?? DateTime.now();
    final q = NameQuery(query);
    final out = <AnalysisItem>[];
    _visit(start, path, (d, dirPath) {
      if (out.length >= limit) return;
      if (!identical(d, start) && q.matches(d.name)) {
        final m = _date(d.mtime);
        if (filter.matches(path: dirPath, isDir: true, size: 0, modified: m, now: at)) {
          out.add(AnalysisItem(path: dirPath, size: 0, isDir: true, modified: m));
        }
      }
      for (var i = 0; i < d.files.length && out.length < limit; i++) {
        final name = d.files.name(i);
        if (!q.matches(name)) continue;
        final item = _item(d, dirPath, i);
        if (filter.matches(path: item.path, isDir: false, size: item.size, modified: item.modified!, now: at)) {
          out.add(item);
        }
      }
    });
    return q.rank(out, (i) => i.name);
  }

  /// Todos os arquivos sob [path] (para a limpeza, que aplica as próprias regras).
  Iterable<AnalysisItem> files(String path) sync* {
    final start = nodeAt(path);
    if (start == null) return;
    final stack = [(start, path)];
    while (stack.isNotEmpty) {
      final (d, dirPath) = stack.removeLast();
      for (var i = 0; i < d.files.length; i++) {
        yield _item(d, dirPath, i);
      }
      for (final c in d.dirs) {
        stack.add((c, joinPath(dirPath, c.name)));
      }
    }
  }

  void _files(String path, void Function(IndexDir d, String dirPath, int i) f) {
    final start = nodeAt(path);
    if (start == null) return;
    _visit(start, path, (d, dirPath) {
      for (var i = 0; i < d.files.length; i++) {
        f(d, dirPath, i);
      }
    });
  }
}

/// Visita [node] e as subpastas aceitas por [enter] (que não vale para o próprio [node]).
void _visit(IndexDir node, String path, void Function(IndexDir d, String path) f, [bool Function(IndexDir d)? enter]) {
  f(node, path);
  for (final c in node.dirs) {
    if (enter == null || enter(c)) _visit(c, joinPath(path, c.name), f, enter);
  }
}

DateTime _date(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);

/// Agora em ms: é a precisão salva em disco.
DateTime _now() => _date(DateTime.now().millisecondsSinceEpoch);

AnalysisItem _item(IndexDir d, String dirPath, int i) =>
    AnalysisItem(path: joinPath(dirPath, d.files.name(i)), size: d.files.sizes[i], modified: _date(d.files.mtimes[i]));

/// Arquivos achados por uma consulta sem um objeto por arquivo: cada um é (pasta, posição) em listas
/// compactas. Os [AnalysisItem]s só são criados para o trecho pedido ([page]).
class FileHits extends Iterable<AnalysisItem> {
  FileHits._(this._dirs, this._paths, this._dir, this._file);

  static final none = FileHits._(const [], const [], Int32List(0), Int32List(0));

  static int bySize(FileHits h, int a, int b) => h.size(b).compareTo(h.size(a));
  static int newest(FileHits h, int a, int b) => h.mtime(b).compareTo(h.mtime(a));

  final List<IndexDir> _dirs;
  final List<String> _paths;
  final Int32List _dir, _file;

  @override
  int get length => _dir.length;
  @override
  Iterator<AnalysisItem> get iterator => Iterable.generate(length, item).iterator;
  @override
  AnalysisItem elementAt(int index) => item(index);

  IndexDir dir(int k) => _dirs[_dir[k]];
  String dirPath(int k) => _paths[_dir[k]];
  int fileIndex(int k) => _file[k];
  String name(int k) => dir(k).files.name(_file[k]);
  int size(int k) => dir(k).files.sizes[_file[k]];
  int mtime(int k) => dir(k).files.mtimes[_file[k]];

  late final int totalBytes = () {
    var t = 0;
    for (var k = 0; k < length; k++) {
      t += size(k);
    }
    return t;
  }();

  AnalysisItem item(int k) => _item(dir(k), dirPath(k), _file[k]);

  /// Até [limit] itens a partir de [offset].
  List<AnalysisItem> page(int offset, int limit) => [
    for (var k = offset; k < min(length, offset + limit); k++) item(k),
  ];
}

extension SortedHits on FileHits {
  FileHits sorted(ItemSort sort) {
    final names = sort == ItemSort.name ? [for (var k = 0; k < length; k++) name(k).toLowerCase()] : const <String>[];
    return _ordered(switch (sort) {
      ItemSort.largest => FileHits.bySize,
      ItemSort.smallest => (h, a, b) => h.size(a).compareTo(h.size(b)),
      ItemSort.newest => FileHits.newest,
      ItemSort.oldest => (h, a, b) => h.mtime(a).compareTo(h.mtime(b)),
      ItemSort.name => (_, a, b) => names[a].compareTo(names[b]),
    }, length);
  }

  /// Os [n] primeiros na ordem de [compare] (null = a atual).
  FileHits _ordered(int Function(FileHits h, int a, int b)? compare, int n) {
    final order = List.generate(length, (k) => k);
    if (compare != null) order.sort((a, b) => compare(this, a, b));
    return FileHits._(
      _dirs,
      _paths,
      Int32List.fromList([for (var k = 0; k < n; k++) _dir[order[k]]]),
      Int32List.fromList([for (var k = 0; k < n; k++) _file[order[k]]]),
    );
  }
}

class HitsBuilder {
  final _dirs = <IndexDir>[];
  final _paths = <String>[];
  final _dir = <int>[], _file = <int>[];

  void add(IndexDir d, String dirPath, int i) {
    if (_dirs.isEmpty || !identical(_dirs.last, d)) {
      _dirs.add(d);
      _paths.add(dirPath);
    }
    _dir.add(_dirs.length - 1);
    _file.add(i);
  }

  /// Ordena por [compare] (se houver) e guarda só os [limit] primeiros.
  FileHits done([int Function(FileHits h, int a, int b)? compare, int? limit]) {
    final h = FileHits._(_dirs, _paths, Int32List.fromList(_dir), Int32List.fromList(_file));
    final n = min(h.length, limit ?? h.length);
    return compare == null && n == h.length ? h : h._ordered(compare, n);
  }
}

// ---------------------------------------------------------------------------------------------
// Varredura

/// Uma pasta listada (sem descer): seus arquivos com stat e os nomes das subpastas a visitar.
class _Listing {
  const _Listing(this.mtime, this.flags, this.files, this.subdirs);
  final int mtime, flags;
  final DirFiles files;
  final List<String> subdirs;
}

/// Mesmas regras de [walkFiles]: não segue links/junctions e pula [skipDirNames].
_Listing _listDir(String path) {
  final mtime = FileStat.statSync(path).modified.millisecondsSinceEpoch;
  var flags = 0;
  List<FileSystemEntity> list;
  try {
    list = Directory(path).listSync(followLinks: false);
  } on FileSystemException {
    list = const [];
    flags |= _fUnlisted;
  }
  final names = StringBuffer();
  final ends = <int>[], sizes = <int>[], mtimes = <int>[], kinds = <int>[];
  final subdirs = <String>[];
  for (final e in list) {
    final name = baseName(e.path);
    if (e is Directory) {
      skipDirNames.contains(name) ? flags |= _fUnlisted : subdirs.add(name);
      continue;
    }
    if (e is! File) {
      flags |= _fUnlisted;
      continue;
    }
    final st = e.statSync();
    if (st.type == FileSystemEntityType.notFound) continue; // sumiu durante a varredura
    if (name == '.nomedia') flags |= _fNomedia;
    names.write(name);
    ends.add(names.length);
    sizes.add(st.size);
    mtimes.add(st.modified.millisecondsSinceEpoch);
    kinds.add(FileKind.of(name).index);
  }
  final files = sizes.isEmpty
      ? DirFiles.empty
      : DirFiles(
          names.toString(),
          Uint32List.fromList(ends),
          Int64List.fromList(sizes),
          Int64List.fromList(mtimes),
          Uint8List.fromList(kinds),
        );
  return _Listing(mtime, flags, files, subdirs);
}

/// Conta arquivos e avisa no máximo a cada 150 ms (mesmo ritmo dos [Job]s).
class _Ticker {
  _Ticker(this.send);
  final ScanProgress send;
  int total = 0;
  var _last = DateTime.now();

  void call(int files, String dir) {
    total += files;
    final now = DateTime.now();
    if (now.difference(_last).inMilliseconds >= 150) {
      _last = now;
      send(total, dir);
    }
  }
}

IndexDir _scanTree(String path, String name, _Ticker tick) {
  final l = _listDir(path);
  tick(l.files.length, path);
  return IndexDir(name, l.mtime, l.flags, l.files, [for (final d in l.subdirs) _scanTree(joinPath(path, d), d, tick)]);
}

/// Varredura completa numa única thread (testes, relatório dentro de um isolate).
StorageIndex scanIndexSync(String root, {Report? report}) {
  final started = _now();
  final tree = _scanTree(root, root, _Ticker((n, _) => report?.call(n)));
  return StorageIndex(root, tree, started);
}

/// Varre [root] com um grupo de isolates (até 4): as pastas rasas viram tarefas e cada isolate
/// percorre as suas com I/O síncrono. Cancelar encerra todos os isolates.
Job<StorageIndex> scanIndexJob(String root, {ScanProgress? onProgress, int? workers}) {
  final n = workers ?? max(1, min(Platform.numberOfProcessors - 1, 4));
  final inbox = ReceivePort();
  final isolates = <Isolate>[];
  var stopped = false;
  void stop() {
    stopped = true;
    inbox.close();
    for (final i in isolates) {
      i.kill(priority: Isolate.immediate);
    }
  }

  final result = _scanPool(root, n, inbox, isolates, () => stopped, onProgress);
  return Job.wrap(result.whenComplete(stop), onCancel: stop);
}

Future<StorageIndex> _scanPool(
  String root,
  int n,
  ReceivePort inbox,
  List<Isolate> isolates,
  bool Function() stopped,
  ScanProgress? onProgress,
) async {
  final started = _now();
  final done = Completer<void>();
  final ports = List<SendPort?>.filled(n, null);
  final counts = List.filled(n, 0);
  final paths = <String>[], depths = <int>[];
  final queue = <int>[]; // ids de tarefas pendentes
  final idle = <int>[];
  final shallow = <int, (_Listing, List<int>)>{}; // id -> listagem e ids das subpastas
  final deep = <int, IndexDir>{};
  var inFlight = 0;

  void add(String path, int depth) {
    paths.add(path);
    depths.add(depth);
    queue.add(paths.length - 1);
  }

  void pump() {
    while (idle.isNotEmpty && queue.isNotEmpty) {
      final id = queue.removeLast();
      inFlight++;
      ports[idle.removeLast()]!.send((id, paths[id], depths[id] >= _splitDepth));
    }
    if (inFlight == 0 && queue.isEmpty && !done.isCompleted) done.complete();
  }

  void finished(int w) {
    inFlight--;
    idle.add(w);
    pump();
  }

  inbox.listen((msg) {
    switch (msg) {
      case (int w, SendPort port):
        ports[w] = port;
        idle.add(w);
        pump();
      case (int w, int files, String dir):
        counts[w] = files;
        onProgress?.call(counts.fold(0, (a, b) => a + b), dir);
      case (int w, int id, IndexDir node):
        deep[id] = node;
        finished(w);
      case (int w, int id, _Listing l):
        shallow[id] = (l, List.generate(l.subdirs.length, (i) => paths.length + i));
        for (final s in l.subdirs) {
          add(joinPath(paths[id], s), depths[id] + 1);
        }
        finished(w);
      case [final Object? error, final Object? stack]: // erro não tratado num isolate
        if (!done.isCompleted) done.completeError('$error', StackTrace.fromString('$stack'));
      case null: // um isolate morreu sem avisar (ex.: sem memória)
        if (!done.isCompleted) done.completeError(StateError(currentL10n.coreJobKilled));
    }
  });

  add(root, 0);
  for (var w = 0; w < n; w++) {
    final iso = await Isolate.spawn(_poolWorker, (w, inbox.sendPort), onError: inbox.sendPort, onExit: inbox.sendPort);
    isolates.add(iso);
    if (stopped()) iso.kill(priority: Isolate.immediate);
  }
  await done.future;

  IndexDir build(int id, String name) {
    final d = deep[id];
    if (d != null) return d;
    final (l, kids) = shallow[id]!;
    return IndexDir(name, l.mtime, l.flags, l.files, [for (final (i, k) in kids.indexed) build(k, l.subdirs[i])]);
  }

  return StorageIndex(root, build(0, root), started);
}

void _poolWorker((int, SendPort) init) {
  final (w, out) = init;
  final inbox = ReceivePort();
  out.send((w, inbox.sendPort));
  final tick = _Ticker((files, dir) => out.send((w, files, dir)));
  inbox.listen((msg) {
    final (id, path, deep) = msg as (int, String, bool);
    if (deep) {
      out.send((w, id, _scanTree(path, baseName(path), tick)));
    } else {
      final l = _listDir(path);
      tick(l.files.length, path);
      out.send((w, id, l));
    }
  });
}

// ---------------------------------------------------------------------------------------------
// Atualização incremental

String _key(String path) {
  var p = Platform.isWindows ? path.replaceAll('/', r'\').toLowerCase() : path;
  while (p.length > 1 && (p.endsWith('/') || p.endsWith(r'\')) && !p.endsWith(r':\')) {
    p = p.substring(0, p.length - 1);
  }
  return p;
}

/// Relista só as pastas cujo mtime mudou (entrou, saiu ou foi renomeado algo nelas) e recalcula os
/// totais para cima. [dirty]: caminhos alterados pelo app; cada um é revarrido inteiro e a pasta
/// onde está é relistada. Cede a vez de tempos em tempos: no isolate do índice, as consultas seguem
/// respondendo (com o índice antigo) enquanto ela roda. [cancelled] interrompe com [JobCancelled].
/// Arquivo que cresce no lugar não muda a pasta: pastas com algo alterado nos últimos [_hotDays] dias são sempre
/// relistadas. Se nada mudou, devolve o próprio [old].
// shortcut: um arquivo parado há mais de [_hotDays] dias que volta a crescer no lugar só aparece na varredura completa.
const _hotDays = 7;

/// A pasta não mudou (nada entrou nem saiu): confere só os arquivos recentes, que podem estar crescendo.
/// Numa Câmera de 60 mil fotos são algumas dezenas, e não 60 mil leituras a cada atualização.
bool _recentChanged(DirFiles f, String dir, int hot) {
  for (var i = 0; i < f.length; i++) {
    if (f.mtimes[i] <= hot) continue;
    final st = FileStat.statSync(joinPath(dir, f.name(i)));
    if (st.size != f.sizes[i] || st.modified.millisecondsSinceEpoch != f.mtimes[i]) return true;
  }
  return false;
}

Future<StorageIndex> refreshIndex(
  StorageIndex old, {
  Iterable<String> dirty = const [],
  Report? report,
  bool Function()? cancelled,
}) async {
  final started = _now();
  final rescan = {for (final d in dirty) _key(d)};
  final relist = {for (final d in dirty) _key(parentOf(d))};
  var checked = 0;
  final tick = _Ticker((n, _) => report?.call(checked + n));
  final pause = Stopwatch()..start();

  Future<void> breathe() async {
    if (cancelled?.call() ?? false) throw const JobCancelled();
    if (pause.elapsedMilliseconds < 8) return;
    await Future<void>.delayed(Duration.zero); // deixa as consultas pendentes rodarem
    pause.reset();
  }

  Future<IndexDir> scan(String path, String name) async {
    await breathe();
    final l = _listDir(path);
    tick(l.files.length, path);
    return IndexDir(name, l.mtime, l.flags, l.files, [for (final d in l.subdirs) await scan(joinPath(path, d), d)]);
  }

  final hot = old.scannedAt.subtract(const Duration(days: _hotDays)).millisecondsSinceEpoch;

  Future<IndexDir> visit(IndexDir node, String path) async {
    await breathe();
    final key = _key(path);
    if (rescan.contains(key)) return scan(path, node.name);
    report?.call(++checked);
    final st = FileStat.statSync(path);
    if (st.type != FileSystemEntityType.directory) return IndexDir(node.name, 0, _fUnlisted, DirFiles.empty, const []);
    if (relist.contains(key) ||
        st.modified.millisecondsSinceEpoch != node.mtime ||
        _recentChanged(node.files, path, hot)) {
      final l = _listDir(path);
      final byName = {for (final c in node.dirs) c.name: c};
      final kids = [
        for (final s in l.subdirs)
          byName[s] != null ? await visit(byName[s]!, joinPath(path, s)) : await scan(joinPath(path, s), s),
      ];
      final same =
          l.mtime == node.mtime &&
          l.flags == node.flags &&
          l.files.sameAs(node.files) &&
          kids.length == node.dirs.length &&
          kids.indexed.every((k) => identical(k.$2, node.dirs[k.$1]));
      return same ? node : IndexDir(node.name, l.mtime, l.flags, l.files, kids);
    }
    final kids = [for (final c in node.dirs) await visit(c, joinPath(path, c.name))];
    for (var i = 0; i < kids.length; i++) {
      if (!identical(kids[i], node.dirs[i])) return node.withDirs(kids);
    }
    return node;
  }

  final tree = await visit(old.tree, old.root);
  return identical(tree, old.tree) ? old : StorageIndex(old.root, tree, started);
}

// ---------------------------------------------------------------------------------------------
// Persistência: binário compacto + gzip. Cabeçalho fora do gzip para checar a versão antes.
// Listas tipadas vão na ordem de bytes do aparelho (little-endian em Android/Windows).

class _Out {
  final _b = BytesBuilder(copy: false);
  final _scratch = ByteData(8);

  void u8(int v) => _b.addByte(v);
  void u32(int v) {
    _scratch.setUint32(0, v, Endian.little);
    _b.add(Uint8List.fromList(_scratch.buffer.asUint8List(0, 4)));
  }

  void i64(int v) {
    _scratch.setInt64(0, v, Endian.little);
    _b.add(Uint8List.fromList(_scratch.buffer.asUint8List(0, 8)));
  }

  void str(String s) {
    final bytes = utf8.encode(s);
    u32(bytes.length);
    _b.add(bytes);
  }

  void list(TypedData t) => _b.add(t.buffer.asUint8List(t.offsetInBytes, t.lengthInBytes));
  Uint8List take() => _b.takeBytes();
}

class _In {
  _In(this._bytes) : _data = ByteData.sublistView(_bytes);
  final Uint8List _bytes;
  final ByteData _data;
  int _at = 0;

  int u8() => _bytes[_at++];
  int u32() => _data.getUint32((_at += 4) - 4, Endian.little);
  int i64() => _data.getInt64((_at += 8) - 8, Endian.little);
  String str() {
    final n = u32();
    return utf8.decode(_bytes.sublist(_at, _at += n));
  }

  ByteBuffer _take(int bytes) => _bytes.sublist(_at, _at += bytes).buffer; // cópia alinhada
}

Uint8List encodeIndex(StorageIndex idx) {
  final out = _Out()
    ..str(idx.root)
    ..i64(idx.scannedAt.millisecondsSinceEpoch);
  void node(IndexDir d) {
    final f = d.files;
    out
      ..str(d.name)
      ..i64(d.mtime)
      ..u8(d.flags)
      ..u32(f.length)
      ..str(f.names)
      ..list(f.ends)
      ..list(f.sizes)
      ..list(f.mtimes)
      ..list(f.kinds)
      ..u32(d.dirs.length);
    d.dirs.forEach(node);
  }

  node(idx.tree);
  final head = ByteData(8)
    ..setUint32(0, _magic, Endian.little)
    ..setUint32(4, indexFormatVersion, Endian.little);
  return (BytesBuilder(copy: false)
        ..add(head.buffer.asUint8List())
        ..add(gzip.encode(out.take())))
      .takeBytes();
}

/// null se o arquivo for de outra versão/formato; lança se estiver corrompido.
StorageIndex? decodeIndex(Uint8List bytes) {
  if (bytes.length < 8) return null;
  final head = ByteData.sublistView(bytes, 0, 8);
  if (head.getUint32(0, Endian.little) != _magic || head.getUint32(4, Endian.little) != indexFormatVersion) {
    return null;
  }
  final r = _In(Uint8List.fromList(gzip.decode(bytes.sublist(8))));
  final root = r.str();
  final scannedAt = DateTime.fromMillisecondsSinceEpoch(r.i64());
  IndexDir node() {
    final name = r.str(), mtime = r.i64(), flags = r.u8(), n = r.u32();
    final names = r.str();
    final files = n == 0
        ? DirFiles.empty
        : DirFiles(
            names,
            r._take(n * 4).asUint32List(),
            r._take(n * 8).asInt64List(),
            r._take(n * 8).asInt64List(),
            r._take(n).asUint8List(),
          );
    final kids = r.u32();
    return IndexDir(name, mtime, flags, files, [for (var i = 0; i < kids; i++) node()]);
  }

  return StorageIndex(root, node(), scannedAt);
}

String indexFilePath(String dir, String root) =>
    joinPath(dir, 'storage_index_${md5.convert(utf8.encode(_key(root)))}.bin');

/// Grava de forma atômica (temporário + rename). Síncrono: roda no isolate do índice.
void saveIndexSync(StorageIndex idx, String dir) {
  Directory(dir).createSync(recursive: true);
  final path = indexFilePath(dir, idx.root);
  final tmp = File('$path.$pid.${DateTime.now().microsecondsSinceEpoch}.tmp')
    ..writeAsBytesSync(encodeIndex(idx), flush: true);
  tmp.renameSync(path);
}

/// Índice salvo de [root], ou null (sem arquivo, versão antiga ou corrompido: o arquivo é descartado).
StorageIndex? loadIndexSync(String root, String dir) {
  final file = File(indexFilePath(dir, root));
  if (!file.existsSync()) return null;
  try {
    final idx = decodeIndex(file.readAsBytesSync());
    if (idx != null && _key(idx.root) == _key(root)) return idx;
  } on Object {
    // corrompido: cai para a exclusão abaixo
  }
  file.deleteSync();
  return null;
}
