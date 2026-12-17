import 'dart:io';

import 'file_kinds.dart';
import 'text_encoding.dart';

class LyricLine {
  const LyricLine(this.at, this.text);

  /// Momento da linha; null quando a letra não é sincronizada.
  final Duration? at;
  final String text;
}

final _stamp = RegExp(r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');
final _offset = RegExp(r'^\[offset:\s*([+-]?\d+)\]', caseSensitive: false);
final _meta = RegExp(r'^\[[a-z]+:.*\]$', caseSensitive: false); // [ar:...], [ti:...]

/// Lê uma letra no formato LRC. Linhas com vários tempos viram várias linhas.
/// Sem nenhum tempo, devolve o texto como letra simples (at = null).
List<LyricLine> parseLyrics(String src) {
  var offsetMs = 0;
  final synced = <LyricLine>[];
  final plain = <String>[];
  for (final raw in src.split(RegExp(r'\r?\n'))) {
    final line = raw.trim();
    final off = _offset.firstMatch(line);
    if (off != null) {
      offsetMs = int.parse(off.group(1)!);
      continue;
    }
    final stamps = _stamp.allMatches(line).toList();
    if (stamps.isEmpty) {
      if (!_meta.hasMatch(line)) plain.add(line);
      continue;
    }
    final text = line.substring(stamps.last.end).trim();
    for (final m in stamps) {
      final frac = m.group(3) ?? '0';
      final ms = int.parse(frac.padRight(3, '0').substring(0, 3));
      synced.add(
        LyricLine(Duration(minutes: int.parse(m.group(1)!), seconds: int.parse(m.group(2)!), milliseconds: ms), text),
      );
    }
  }
  if (synced.isEmpty) {
    final text = plain.join('\n').trim();
    return text.isEmpty ? const [] : [for (final l in text.split('\n')) LyricLine(null, l)];
  }
  // Um [offset] positivo adianta a letra (padrão do LRC).
  return [
    for (final l in synced)
      LyricLine(Duration(milliseconds: (l.at!.inMilliseconds - offsetMs).clamp(0, 1 << 31)), l.text),
  ]..sort((a, b) => a.at!.compareTo(b.at!));
}

/// Linha atual de uma letra sincronizada, ou -1 antes da primeira.
int lyricIndexAt(List<LyricLine> lines, Duration pos) {
  var i = -1;
  for (final (n, l) in lines.indexed) {
    if (l.at == null || l.at! > pos) break;
    i = n;
  }
  return i;
}

/// Letra de [audio]: o .lrc de mesmo nome ao lado dele, senão a letra gravada nas [tags].
Future<List<LyricLine>> loadLyrics(String audio, Map<String, String> tags) async {
  final ext = extensionOf(audio);
  final stem = ext.isEmpty ? audio : audio.substring(0, audio.length - ext.length - 1);
  for (final candidate in ['$stem.lrc', '$stem.LRC']) {
    final f = File(candidate);
    try {
      if (!await f.exists()) continue;
      final bytes = await f.readAsBytes();
      final lines = parseLyrics(decodeText(bytes, detectEncoding(bytes).$1));
      if (lines.isNotEmpty) return lines;
    } on FileSystemException {
      // Sem acesso ao .lrc: tenta a letra embutida.
    }
  }
  // O FFmpeg chama a letra do ID3 de "lyrics" ou "lyrics-<idioma>"; FLAC/OGG usam "lyrics"/"unsyncedlyrics".
  for (final e in tags.entries) {
    if (e.key.startsWith('lyrics') || e.key == 'unsyncedlyrics') return parseLyrics(e.value);
  }
  return const [];
}
