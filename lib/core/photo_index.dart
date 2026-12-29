import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding, debugPrint;
import 'package:path_provider/path_provider.dart';

import 'analysis.dart';
import 'file_kinds.dart';
import 'file_memo.dart';
import 'fs.dart';
import 'moved_paths.dart';
import 'name_query.dart';
import 'photo_ai.dart';
import 'photo_text.dart';
import 'search_filter.dart';

// Busca no texto das fotos. Quem lê é uma tarefa do Android (PhotoReader.kt), com o app aberto ou fechado; cada foto
// lida é gravada na hora, porque o Android pode interromper a qualquer momento. Tudo fica no aparelho.

const _memo = 'fototexto';
const _minBytes = 15 * 1024; // menor que isto é ícone ou figurinha
const _maxLines = 400; // foto de página de jornal: o bastante para achar
const _readSide = 2048; // decodificar maior gasta memória sem ler melhor
const _photoExts = {'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'};

/// Escolhas da pessoa. Num arquivo próprio: a tarefa em segundo plano não carrega o AppState.
class PhotoIndexConfig {
  const PhotoIndexConfig({this.on = false, this.dirs = const [], this.hidden = const []});
  final bool on;
  final List<String> dirs;
  final List<String> hidden; // pastas e fotos ocultas no app: nem lidas, nem achadas

  Map<String, Object> toJson() => {'on': on, 'dirs': dirs, 'hidden': hidden};

  static PhotoIndexConfig fromJson(Object? j) {
    if (j is! Map) return const PhotoIndexConfig();
    List<String> strings(Object? v) => [
      if (v is List)
        for (final s in v)
          if (s is String) s,
    ];
    return PhotoIndexConfig(on: j['on'] == true, dirs: strings(j['dirs']), hidden: strings(j['hidden']));
  }
}

typedef PhotoIndexProgress = ({int total, int done});

abstract final class PhotoIndex {
  static const _channel = MethodChannel('nexa/platform');
  static PhotoIndexConfig config = const PhotoIndexConfig();
  static String? _dir;
  @visibleForTesting
  static set testDir(String? dir) => _dir = dir;

  static Future<String> dir() async => _dir ??= (await getApplicationSupportDirectory()).path;
  static String _configPath(String dir) => joinPath(dir, 'fotos.json');

  static Future<void> load() async {
    if (!Platform.isAndroid) return;
    config = PhotoIndexConfig.fromJson(await readJsonOrNull(_configPath(await dir())));
    // "Forçar parada" (alguns celulares fazem isso sozinhos) apaga a tarefa agendada: cada abertura a repõe.
    if (config.on) _call('photoReader', {'on': true}).ignore();
  }

  /// Pastas que costumam ter fotos com texto, das que existem.
  static List<String> suggestedDirs(String root) => [
    for (final d in const [
      'DCIM',
      'Pictures',
      'Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Images',
      'Android/media/com.whatsapp.w4b/WhatsApp Business/Media/WhatsApp Business Images',
    ])
      if (Directory(joinPath(root, d)).existsSync()) joinPath(root, d),
  ];

  static Future<void> save(PhotoIndexConfig next) async {
    config = next;
    await writeJsonAtomic(_configPath(await dir()), next.toJson());
    await _call('photoReader', {'on': next.on});
  }

  /// Começa agora, sem esperar o carregador. Continua por alguns minutos se a pessoa sair do app.
  static Future<void> readNow() => _call('photoReaderNow');
  static Future<void> stop() => _call('photoReaderStop');
  static Future<bool> running() async => await _call('photoReaderRunning') ?? false;

  static Future<bool?> _call(String method, [Object? args]) async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<bool>(method, args);
    } on PlatformException catch (e) {
      debugPrint('Leitura das fotos: $e');
      return null;
    }
  }

  static Future<PhotoIndexProgress> progress() async => countPhotos(await dir(), config);

  static Future<int> usedBytes() async {
    final f = File(FileMemo.pathOf(await dir(), _memo));
    return await f.exists() ? await f.length() : 0;
  }

  static Future<void> forget() async {
    final f = File(FileMemo.pathOf(await dir(), _memo));
    if (await f.exists()) await f.delete();
  }

  /// [paths] foram para o cofre: o texto lido delas não pode continuar guardado sem cifra.
  static Future<void> forgetGone(List<String> paths) async {
    final store = await dir();
    if (await File(FileMemo.pathOf(store, _memo)).exists()) await forgetPhotoTexts(store, paths);
  }

  /// O app ocultou ou mudou algo de lugar: as pastas escolhidas seguem, e a foto movida não é lida de novo.
  static Future<void> follow(List<String> hidden, [Map<String, String> moves = const {}]) async {
    if (!config.on) return;
    final dirs = movedPaths(config.dirs, moves);
    if (!identical(dirs, config.dirs) || !listEquals(hidden, config.hidden)) {
      config = PhotoIndexConfig(on: true, dirs: dirs, hidden: hidden);
      await writeJsonAtomic(_configPath(await dir()), config.toJson());
    }
    if (moves.isNotEmpty) await _movedAway(await dir(), moves);
  }

  static Future<List<AnalysisItem>> search(String root, String query, SearchFilter filter) async =>
      config.on ? _searchAway(await dir(), root, query, filter, config.hidden) : const [];
}

// Nível superior: as closures vão para outro isolate.
Future<PhotoIndexProgress> countPhotos(String dir, PhotoIndexConfig c) => Isolate.run(() {
  final photos = listPhotos(c.dirs, c.hidden), memo = FileMemo.open(dir, _memo);
  return (total: photos.length, done: photos.where((p) => _known(memo, p)).length);
});
Future<List<PhotoFile>> _pendingAway(String dir, PhotoIndexConfig c) => Isolate.run(() {
  final memo = FileMemo.open(dir, _memo);
  return [
    for (final p in listPhotos(c.dirs, c.hidden))
      if (!_known(memo, p)) p,
  ];
});
Future<void> _movedAway(String dir, Map<String, String> moves) => Isolate.run(() => movePhotoTexts(dir, moves));
Future<void> forgetPhotoTexts(String dir, List<String> paths) =>
    Isolate.run(() => FileMemo.forgetGone(dir, _memo, paths));
Future<List<AnalysisItem>> _searchAway(String dir, String root, String q, SearchFilter f, List<String> hidden) =>
    Isolate.run(() => searchPhotoTexts(dir, root, q, filter: f, hidden: hidden));

typedef PhotoFile = ({String path, int size, int modified});

bool _known(FileMemo memo, PhotoFile p) {
  final e = memo.entry(p.path);
  return e != null && e.$1 == p.size && e.$2 == p.modified;
}

bool _isHidden(String path, List<String> hidden) => hidden.any((h) => isWithin(h, path));

/// Fotos de [dirs] e das subpastas, mais novas primeiro. Pastas com ponto no nome ficam de fora.
List<PhotoFile> listPhotos(List<String> dirs, List<String> hidden) {
  final found = <String, PhotoFile>{};
  final stack = [...dirs];
  while (stack.isNotEmpty) {
    final dir = stack.removeLast();
    if (_isHidden(dir, hidden)) continue;
    final List<FileSystemEntity> list;
    try {
      list = Directory(dir).listSync(followLinks: false);
    } on FileSystemException {
      continue;
    }
    for (final e in list) {
      if (baseName(e.path).startsWith('.')) continue;
      if (e is Directory) {
        stack.add(e.path);
      } else if (e is File && _photoExts.contains(extensionOf(e.path)) && !_isHidden(e.path, hidden)) {
        final st = e.statSync();
        if (st.size < _minBytes) continue;
        found[e.path] = (path: e.path, size: st.size, modified: st.modified.millisecondsSinceEpoch);
      }
    }
  }
  return found.values.toList()..sort((a, b) => b.modified.compareTo(a.modified));
}

/// Uma linha guardada: o texto e os cantos, de 0 a 10000 na largura e na altura da foto.
List<Object> _packLine(TextLine l, ui.Image photo) => [
  l.text,
  for (final c in l.corners) ...[(c.dx / photo.width * 10000).round(), (c.dy / photo.height * 10000).round()],
];

/// Lê o que falta. Devolve quantas fotos leu. [stopped] é consultado entre uma linha e outra.
Future<int> readPendingPhotos(
  String dir,
  PhotoIndexConfig config,
  Future<TextEngine> Function() open, {
  required bool Function() stopped,
}) async {
  final pending = await _pendingAway(dir, config);
  if (pending.isEmpty || stopped()) return 0;
  final engine = await open();
  var n = 0;
  try {
    for (final p in pending) {
      if (stopped()) break;
      var lines = const <List<Object>>[];
      try {
        final photo = await decodePhoto(p.path, _readSide);
        try {
          final read = await readPhotoText(photo, engine, cancelled: stopped);
          if (stopped()) break; // pela metade: fica para a próxima
          lines = [for (final l in read.take(_maxLines)) _packLine(l, photo)];
        } finally {
          photo.dispose();
        }
      } on PlatformException {
        rethrow; // o motor falhou, não a foto: não marca nada como lido
      } on Object catch (e) {
        debugPrint('Foto ilegível: $e'); // estragada ou de formato estranho: não tenta de novo toda noite
      }
      FileMemo.append(dir, _memo, [(p.path, (p.size, p.modified, lines))]);
      n++;
    }
  } finally {
    await engine.close();
  }
  return n;
}

void movePhotoTexts(String dir, Map<String, String> moves) {
  final memo = FileMemo.open(dir, _memo);
  FileMemo.append(dir, _memo, [
    for (final (path, e) in memo.all)
      if (movedPath(path, moves) case final to when to != path) (to, e),
  ]);
}

/// Fotos em [root] com todas as palavras de [query] no texto, mais novas primeiro. As que já aparecem pelo nome ficam
/// de fora. O trecho traz a linha achada e a seguinte.
List<AnalysisItem> searchPhotoTexts(
  String dir,
  String root,
  String query, {
  SearchFilter filter = const SearchFilter(),
  List<String> hidden = const [],
  int limit = 200,
}) {
  final words = foldName(query.trim()).split(RegExp(r'\s+'))..removeWhere((w) => w.isEmpty);
  if (words.isEmpty || words.every((w) => w.length < 2)) return const [];
  final byName = NameQuery(query), out = <AnalysisItem>[];
  final hits = <(String, MemoEntry, List<List<Object?>>)>[];
  for (final (path, e) in FileMemo.open(dir, _memo).all) {
    final value = e.$3;
    if (value is! List || value.isEmpty || !isWithin(root, path) || byName.matches(baseName(path))) continue;
    final lines = [
      for (final l in value)
        if (l is List && l.length == 9 && l.first is String) l.cast<Object?>(),
    ];
    final text = foldName(lines.map((l) => l.first! as String).join('\n'));
    if (words.every(text.contains)) hits.add((path, e, lines));
  }
  hits.sort((a, b) => b.$2.$2.compareTo(a.$2.$2));
  for (final (path, e, lines) in hits) {
    if (out.length >= limit) break;
    if (_isHidden(path, hidden)) continue;
    // Só o que continua no lugar e igual ao que foi lido.
    final st = File(path).statSync();
    if (st.type != FileSystemEntityType.file || st.size != e.$1 || st.modified.millisecondsSinceEpoch != e.$2) continue;
    if (!filter.matches(path: path, isDir: false, size: st.size, modified: st.modified)) continue;
    int score(List<Object?> l) => words.where(foldName(l.first! as String).contains).length;
    var best = 0;
    for (var i = 1; i < lines.length; i++) {
      if (score(lines[i]) > score(lines[best])) best = i;
    }
    out.add(
      AnalysisItem(
        path: path,
        size: st.size,
        modified: st.modified,
        snippet: [lines[best].first, if (best + 1 < lines.length) lines[best + 1].first].join(' · '),
        marks: [
          for (final l in lines)
            if (score(l) > 0) [for (final n in l.skip(1)) (n! as num) / 10000],
        ],
      ),
    );
  }
  return out;
}

/// Partes de [text] que casam com as palavras de [query], para destacar: (início, fim), em ordem e sem sobrepor.
List<(int, int)> wordRanges(String text, String query) {
  final folded = foldName(text);
  if (folded.length != text.length) return const []; // acento solto mudou o tamanho: melhor não destacar errado
  final found = <(int, int)>[];
  for (final w in foldName(query.trim()).split(RegExp(r'\s+'))) {
    if (w.isEmpty) continue;
    for (var at = folded.indexOf(w); at >= 0; at = folded.indexOf(w, at + w.length)) {
      found.add((at, at + w.length));
    }
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  final out = <(int, int)>[];
  for (final (a, b) in found) {
    out.isNotEmpty && a <= out.last.$2 ? out.last = (out.last.$1, max(out.last.$2, b)) : out.add((a, b));
  }
  return out;
}

/// Entrada da tarefa do Android, num motor Flutter sem tela.
@pragma('vm:entry-point')
Future<void> photoReaderMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nexa/photo_reader');
  var stop = false;
  channel.setMethodCallHandler((call) async {
    if (call.method == 'stop') stop = true;
  });
  try {
    final dir = (await getApplicationSupportDirectory()).path;
    final config = PhotoIndexConfig.fromJson(jsonDecode(await File(PhotoIndex._configPath(dir)).readAsString()));
    if (config.on && await PhotoModel.text.missing() == 0) {
      await readPendingPhotos(dir, config, openTextEngine, stopped: () => stop);
    }
  } on Object catch (e) {
    debugPrint('Leitura das fotos: $e');
  }
  await channel.invokeMethod<void>('done');
}
