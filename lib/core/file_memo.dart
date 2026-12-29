import 'dart:convert';
import 'dart:io';

import 'fs.dart';

/// O que se sabe de um arquivo: o resultado vale enquanto o tamanho e a data (ms) forem estes.
typedef MemoEntry = (int size, int modified, Object? value);

/// Resultado caro por arquivo (hash, dados do APK), guardado entre aberturas do app. Vale enquanto o tamanho e a
/// data do arquivo no disco forem os mesmos. I/O síncrono: feito para os isolates das análises.
///
/// No disco é um registro que só cresce pelo fim (uma linha por resultado, vale a última): guardar o progresso
/// custa só o que é novo, por maior que seja o total.
class FileMemo {
  FileMemo._(this._file, this._entries);

  /// [dir] null = só na memória. Linha danificada (ex.: o app morreu gravando) é ignorada.
  factory FileMemo.open(String? dir, String name) {
    if (dir == null) return FileMemo._(null, {});
    final file = File(pathOf(dir, name));
    final entries = <String, MemoEntry>{};
    var lines = 0;
    try {
      final old = File(joinPath(dir, 'memo_$name.json')); // formato até a 1.10.0
      if (old.existsSync()) old.deleteSync();
      if (file.existsSync()) {
        for (final line in const LineSplitter().convert(utf8.decode(file.readAsBytesSync(), allowMalformed: true))) {
          lines++;
          try {
            if (jsonDecode(line) case [final String key, final int size, final int modified, final Object? value]) {
              entries[key] = (size, modified, value);
            }
          } on FormatException {
            continue;
          }
        }
      }
    } on FileSystemException {
      // Sem acesso: começa do que deu para ler.
    }
    final memo = FileMemo._(file, entries);
    if (lines > _compactFrom && lines > 2 * memo._alive) memo._compact();
    return memo;
  }

  static String pathOf(String dir, String name) => joinPath(dir, 'memo_$name.jsonl');

  /// Os resultados de tipo '', sem conferir o disco.
  Iterable<(String path, MemoEntry entry)> get all sync* {
    for (final MapEntry(:key, :value) in _entries.entries) {
      if (key.endsWith('|')) yield (key.substring(0, key.length - 1), value);
    }
  }

  /// Acrescenta resultados de arquivos (tipo '') sem carregar os que já existem.
  static void append(String? dir, String name, List<(String path, MemoEntry entry)> results) {
    if (dir == null) return;
    final memo = FileMemo._(File(pathOf(dir, name)), {});
    for (final (path, e) in results) {
      memo._pending.writeln(jsonEncode(['$path|', e.$1, e.$2, e.$3]));
    }
    memo.save();
  }

  /// Tira do disco os resultados dos arquivos que não existem mais, se algum deles estava em [paths].
  static void forgetGone(String dir, String name, List<String> paths) {
    final memo = FileMemo.open(dir, name);
    if (memo.all.any((e) => paths.any((p) => isWithin(p, e.$1)) && !File(e.$1).existsSync())) memo._compact();
  }

  static const _compactFrom = 20000;
  static const _saveEvery = Duration(seconds: 5);

  final File? _file;
  final Map<String, MemoEntry> _entries; // "caminho|tipo" -> resultado
  final _pending = StringBuffer();
  final _sinceSave = Stopwatch()..start();

  int get _alive => _entries.length;

  /// O resultado guardado de [path], ou [compute] (guardado em seguida). [kind] separa resultados diferentes do
  /// mesmo arquivo. Lança o que [compute] lançar, sem guardar nada.
  T of<T>(String path, T Function() compute, {String kind = ''}) {
    final have = peek<T>(path, kind: kind);
    if (have != null) return have.$1;
    final before = File(path).statSync();
    final value = compute();
    put(path, value, kind: kind, size: before.size, modified: before.modified);
    return value;
  }

  /// O que está guardado, sem conferir o disco.
  MemoEntry? entry(String path, {String kind = ''}) => _entries['$path|$kind'];

  /// (resultado,) se ainda vale; null = precisa calcular.
  (T,)? peek<T>(String path, {String kind = ''}) {
    final e = entry(path, kind: kind);
    if (e == null || e.$3 is! T) return null;
    final now = File(path).statSync();
    if (now.size != e.$1 || now.modified.millisecondsSinceEpoch != e.$2) return null;
    return (e.$3 as T,);
  }

  /// [size] e [modified]: de antes do cálculo, para um arquivo alterado no meio não ficar com o resultado velho.
  void put(String path, Object? value, {String kind = '', required int size, required DateTime modified}) {
    final key = '$path|$kind', ms = modified.millisecondsSinceEpoch;
    _entries[key] = (size, ms, value);
    if (_file == null) return;
    _pending.writeln(jsonEncode([key, size, ms, value]));
    // De tempos em tempos: uma análise cancelada no meio continua de onde parou.
    if (_sinceSave.elapsed > _saveEvery) save();
  }

  void save() {
    _sinceSave.reset();
    if (_pending.isEmpty) return;
    try {
      // Começa em linha nova: uma gravação anterior cortada no meio não estraga a primeira desta.
      _file!.writeAsStringSync('\n$_pending', mode: FileMode.append);
      _pending.clear();
    } on FileSystemException {
      // Sem espaço ou sem acesso: a análise continua, só não fica guardada.
    }
  }

  /// Regrava só o que vale: sem as linhas repetidas e sem os arquivos que não existem mais.
  void _compact() {
    _entries.removeWhere((key, _) => !File(key.substring(0, key.lastIndexOf('|'))).existsSync());
    final file = _file!;
    try {
      final tmp = File('${file.path}.$pid.${identityHashCode(this)}.tmp');
      final out = tmp.openSync(mode: FileMode.write);
      try {
        for (final e in _entries.entries) {
          out.writeStringSync('${jsonEncode([e.key, e.value.$1, e.value.$2, e.value.$3])}\n');
        }
      } finally {
        out.closeSync();
      }
      tmp.renameSync(file.path);
    } on FileSystemException {
      // Fica como estava: só ocupa mais espaço.
    }
  }
}
