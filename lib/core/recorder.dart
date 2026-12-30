import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart' show appLocale;
import 'file_kinds.dart' show extensionOf;
import 'fs.dart';

const _channel = MethodChannel('nexa/recorder');

/// O que o gravador está fazendo agora. [level]: a altura do som, de 0 a 1.
typedef RecorderState = ({bool on, bool paused, bool saving, Duration time, String path, double level});

const recorderIdle = (on: false, paused: false, saving: false, time: Duration.zero, path: '', level: 0.0);

/// O gravador de voz do Android (RecorderService.kt). Ele segue mesmo com o app fechado.
abstract final class Recorder {
  static void Function(RecorderState)? _listener;

  /// Chamado quando a notificação pausa ou termina a gravação.
  static void listen(void Function(RecorderState)? f) {
    _listener = f;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') _listener?.call(_read(call.arguments as Map));
    });
  }

  static RecorderState _read(Map<Object?, Object?>? m) => m == null
      ? recorderIdle
      : (
          on: m['on'] == true,
          paused: m['paused'] == true,
          saving: m['saving'] == true,
          time: Duration(milliseconds: (m['ms'] as num? ?? 0).toInt()),
          path: m['path'] as String? ?? '',
          level: ((m['level'] as num? ?? 0) / 32767).clamp(0.0, 1.0).toDouble(),
        );

  static Future<RecorderState> state() async => _read(await _channel.invokeMapMethod('state'));
  static Future<RecorderState> start(String path) async =>
      _read(await _channel.invokeMapMethod('start', {'path': path, 'language': appLocale.languageCode}));
  static Future<RecorderState> pause() async => _read(await _channel.invokeMapMethod('pause'));

  /// Termina e devolve onde ficou.
  static Future<String> stop() async => (await _channel.invokeMethod<String>('stop'))!;

  /// Guarda o que sobrou de uma gravação interrompida.
  static Future<List<String>> recover() async => await _channel.invokeListMethod<String>('recover') ?? const [];
}

String recordingName(String word, DateTime now) {
  String two(int v) => '$v'.padLeft(2, '0');
  return '$word ${now.year}-${two(now.month)}-${two(now.day)} ${two(now.hour)}h${two(now.minute)}.m4a';
}

class RecordingMark {
  const RecordingMark(this.at, this.name);
  final Duration at;
  final String name;
}

typedef Recording = ({String path, int size, DateTime modified, List<RecordingMark> marks});

/// Os momentos marcados em cada gravação, por caminho. Renomeada ou mudada de pasta por outro caminho, a gravação é
/// reconhecida pelo tamanho, que não muda.
abstract final class RecordingMarks {
  static Future<String> _file() async => joinPath((await getApplicationSupportDirectory()).path, 'gravacoes.json');
  static Future<void> _saving = Future.value();

  static Future<Map<String, Object?>> _load() async {
    final j = await readJsonOrNull(await _file());
    return j is Map ? j.cast<String, Object?>() : {};
  }

  static Future<void> _change(void Function(Map<String, Object?> all) edit) => _saving = _saving
      .then((_) async {
        final all = await _load();
        edit(all);
        await writeJsonAtomic(await _file(), all);
      })
      .catchError((Object _) {}); // sem espaço para as marcas: a gravação é o que importa

  static List<RecordingMark> _marks(Object? entry) => [
    if (entry is Map)
      for (final m in entry['m'] as List? ?? const [])
        if (m is List && m.length == 2 && m[0] is int) RecordingMark(Duration(milliseconds: m[0] as int), '${m[1]}'),
  ];

  static Future<void> save(String path, List<RecordingMark> marks, {int? size}) => _change((all) {
    if (marks.isEmpty) {
      all.remove(path);
      return;
    }
    all[path] = {
      's': size ?? (all[path] as Map?)?['s'],
      'm': [
        for (final m in marks) [m.at.inMilliseconds, m.name],
      ],
    };
  });

  static Future<List<RecordingMark>> of(String path) async {
    await _saving;
    return _marks((await _load())[path]);
  }

  static Future<void> moved(String from, String to) => _change((all) {
    if (all.remove(from) case final m?) all[to] = m;
  });

  /// As gravações em [dir], mais novas primeiro, com as marcas.
  static Future<List<Recording>> list(String dir) async {
    await _saving;
    final all = await _load();
    final files = <(String, FileStat)>[];
    if (await Directory(dir).exists()) {
      await for (final e in Directory(dir).list(followLinks: false)) {
        if (e is File && extensionOf(e.path) == 'm4a') files.add((e.path, await e.stat()));
      }
    }
    final here = {for (final (p, _) in files) p};
    final moves = <String, String>{};
    final out = <Recording>[];
    for (final (path, st) in files) {
      var entry = all[path];
      if (entry == null) {
        for (final MapEntry(:key, :value) in all.entries) {
          if (!here.contains(key) && !moves.containsKey(key) && value is Map && value['s'] == st.size) {
            entry = value;
            moves[key] = path;
            break;
          }
        }
      }
      out.add((path: path, size: st.size, modified: st.modified, marks: _marks(entry)));
    }
    for (final MapEntry(key: from, value: to) in moves.entries) {
      await moved(from, to);
    }
    return out..sort((a, b) => b.modified.compareTo(a.modified));
  }
}
