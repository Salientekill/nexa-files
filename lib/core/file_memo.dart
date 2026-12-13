import 'dart:convert';
import 'dart:io';

import 'fs.dart';

/// Resultado caro por arquivo (hash, dados do APK), guardado entre aberturas do app. Vale enquanto o tamanho e a
/// data do arquivo no disco forem os mesmos. I/O síncrono: feito para os isolates das análises.
class FileMemo {
  FileMemo._(this._file, this._entries);

  /// [dir] null = só na memória. Arquivo ausente ou danificado: começa vazio.
  factory FileMemo.open(String? dir, String name) {
    if (dir == null) return FileMemo._(null, {});
    final file = File(joinPath(dir, 'memo_$name.json'));
    try {
      return FileMemo._(file, jsonDecode(file.readAsStringSync()) as Map<String, dynamic>);
    } on Object {
      return FileMemo._(file, {});
    }
  }

  static const _maxEntries = 60000;
  static const _saveEvery = Duration(seconds: 5);

  final File? _file;
  final Map<String, dynamic> _entries; // "caminho|tipo" -> [tamanho, data em ms, resultado]
  final _sinceSave = Stopwatch()..start();
  bool _changed = false;

  /// O resultado guardado de [path], ou [compute] (guardado em seguida). [kind] separa resultados diferentes do
  /// mesmo arquivo. Lança o que [compute] lançar, sem guardar nada.
  T of<T>(String path, T Function() compute, {String kind = ''}) {
    final have = peek<T>(path, kind: kind);
    if (have != null) return have.$1;
    final before = File(path).statSync();
    final value = compute();
    put(path, value, kind: kind, stat: before);
    return value;
  }

  /// (resultado,) se ainda vale; null = precisa calcular.
  (T,)? peek<T>(String path, {String kind = ''}) {
    final e = _entries['$path|$kind'];
    if (e is! List || e.length != 3 || e[2] is! T) return null;
    final now = File(path).statSync();
    if (now.size != e[0] || now.modified.millisecondsSinceEpoch != e[1]) return null;
    return (e[2] as T,);
  }

  /// [stat]: de antes do cálculo, para um arquivo alterado no meio não ficar com o resultado velho.
  void put(String path, Object? value, {String kind = '', required FileStat stat}) {
    final key = '$path|$kind';
    _entries
      ..remove(key) // volta para o fim: quem sai primeiro é o mais antigo
      ..[key] = [stat.size, stat.modified.millisecondsSinceEpoch, value];
    _changed = true;
    // De tempos em tempos: uma análise cancelada no meio continua de onde parou.
    if (_sinceSave.elapsed > _saveEvery) save();
  }

  void save() {
    _sinceSave.reset();
    final file = _file;
    if (file == null || !_changed) return;
    while (_entries.length > _maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    try {
      final tmp = File('${file.path}.$pid.${identityHashCode(this)}.tmp')..writeAsStringSync(jsonEncode(_entries));
      tmp.renameSync(file.path);
      _changed = false;
    } on FileSystemException {
      // Sem espaço ou sem acesso: a análise continua, só não fica guardada.
    }
  }
}
