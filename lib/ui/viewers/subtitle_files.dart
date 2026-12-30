import 'dart:convert';
import 'dart:io';

import 'package:video_player/video_player.dart';

import '../../core/file_kinds.dart' show extensionOf;
import '../../core/resume_store.dart' show SubtitleStore;
import '../../core/fs.dart' show baseName;

import 'video_tracks.dart' show cleanSubtitleLine;

/// Legendas externas que o player lê (ao lado do vídeo ou por "Importar legenda").
const subtitleExts = {'srt', 'vtt', 'ass', 'ssa', 'smi', 'sami'};

/// Lê uma legenda externa de qualquer formato de [subtitleExts].
Future<ClosedCaptionFile> readCaptions(File f) async {
  final bytes = await f.readAsBytes();
  // Muitas legendas brasileiras antigas são Latin-1, não UTF-8.
  final text = utf8.decode(bytes, allowMalformed: true);
  final fixed = text.contains('\uFFFD') ? latin1.decode(bytes) : text;
  return switch (extensionOf(f.path)) {
    'vtt' => WebVTTCaptionFile(fixed),
    'ass' || 'ssa' => AssCaptionFile(fixed),
    'smi' || 'sami' => SmiCaptionFile(fixed),
    _ => SubRipCaptionFile(fixed),
  };
}

/// A legenda deste vídeo: a importada antes ou a que tem o mesmo nome dele (filme.srt, .vtt, .ass…). null: não há.
Future<({String name, ClosedCaptionFile captions})?> captionsFor(String video) async {
  if (await SubtitleStore.get(video) case (final file, final name)?) {
    try {
      return (name: name, captions: await readCaptions(file));
    } on Object {
      // estragou depois de importada: segue com a do lado do vídeo
    }
  }
  final dot = video.lastIndexOf('.');
  final stem = dot > 0 ? video.substring(0, dot) : video;
  for (final ext in [
    for (final e in subtitleExts) ...[e, e.toUpperCase()],
  ]) {
    final f = File('$stem.$ext');
    if (await f.exists()) return (name: baseName(f.path), captions: await readCaptions(f));
  }
  return null;
}

/// [captions] em .srt, o formato que as TVs entendem, já com o atraso acertado no player.
String toSrt(List<Caption> captions, {Duration delay = Duration.zero}) {
  String time(Duration d) {
    String two(int n) => '$n'.padLeft(2, '0');
    final ms = '${d.inMilliseconds % 1000}'.padLeft(3, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)},$ms';
  }

  final out = StringBuffer();
  var n = 0;
  for (final c in captions) {
    final start = c.start + delay, end = c.end + delay, text = c.text.trim();
    if (text.isEmpty || end <= Duration.zero) continue;
    out.write('${++n}\r\n${time(start.isNegative ? Duration.zero : start)} --> ${time(end)}\r\n');
    // Uma linha vazia encerraria a fala antes da hora.
    out.write('${text.split(RegExp(r'\s*\n\s*')).join('\r\n')}\r\n\r\n');
  }
  return '$out';
}

/// Legenda .ass/.ssa: só o texto dos "Dialogue:" (estilos, posição e efeitos ficam de fora).
// shortcut: linhas simultâneas (placas, karaokê) mostram só a primeira; juntar se alguém pedir.
class AssCaptionFile extends ClosedCaptionFile {
  AssCaptionFile(String text) : captions = _parse(text);

  @override
  final List<Caption> captions;

  static final _time = RegExp(r'^(\d+):(\d{1,2}):(\d{1,2})[.:](\d{1,3})$');

  static Duration? _at(String s) {
    final m = _time.firstMatch(s.trim());
    if (m == null) return null;
    final frac = m[4]!.padRight(3, '0'); // centésimos (ASS) viram milésimos
    return Duration(
      hours: int.parse(m[1]!),
      minutes: int.parse(m[2]!),
      seconds: int.parse(m[3]!),
      milliseconds: int.parse(frac),
    );
  }

  static List<Caption> _parse(String text) {
    var fields = const ['layer', 'start', 'end', 'style', 'name', 'marginl', 'marginr', 'marginv', 'effect', 'text'];
    final out = <Caption>[];
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      final lower = line.toLowerCase();
      if (lower.startsWith('format:') && lower.contains('text')) {
        fields = [for (final f in line.substring(7).split(',')) f.trim().toLowerCase()];
        continue;
      }
      if (!lower.startsWith('dialogue:')) continue;
      // O texto é o último campo e pode ter vírgulas: corta só as primeiras.
      final parts = line.substring(9).split(',');
      if (parts.length < fields.length) continue;
      final values = [...parts.take(fields.length - 1), parts.skip(fields.length - 1).join(',')];
      final start = _at(values[fields.indexOf('start')]);
      final end = _at(values[fields.indexOf('end')]);
      final body = cleanSubtitleLine(values.last);
      if (start == null || end == null || body.isEmpty) continue;
      out.add(Caption(number: out.length + 1, start: start, end: end, text: body));
    }
    out.sort((a, b) => a.start.compareTo(b.start));
    return out;
  }
}

/// Legenda .smi/.sami: cada `<SYNC Start=ms>` vale até o próximo; "&nbsp;" sozinho apaga a tela.
class SmiCaptionFile extends ClosedCaptionFile {
  SmiCaptionFile(String text) : captions = _parse(text);

  @override
  final List<Caption> captions;

  static final _sync = RegExp(r'<sync[^>]*start\s*=\s*"?(\d+)[^>]*>', caseSensitive: false);
  static final _br = RegExp(r'<br\s*/?>', caseSensitive: false);
  static final _tag = RegExp(r'<[^>]*>');

  static String _clean(String s) => s
      .replaceAll(RegExp(r'\s*\n\s*'), ' ')
      .replaceAll(_br, '\n')
      .replaceAll(_tag, '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&amp;', '&')
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .join('\n');

  static List<Caption> _parse(String text) {
    final body = text.split(RegExp(r'</body>', caseSensitive: false)).first;
    final syncs = _sync.allMatches(body).toList();
    final out = <Caption>[];
    int ms(RegExpMatch m) => int.parse(m[1]!);
    for (var i = 0; i < syncs.length; i++) {
      final s = syncs[i];
      // Arquivos com dois idiomas repetem o mesmo Start: fica o primeiro (o idioma de cima).
      if (out.isNotEmpty && out.last.start.inMilliseconds == ms(s)) continue;
      final line = _clean(body.substring(s.end, i + 1 < syncs.length ? syncs[i + 1].start : body.length));
      if (line.isEmpty) continue;
      final later = syncs.skip(i + 1).where((n) => ms(n) > ms(s)).firstOrNull;
      // Último bloco sem fim marcado: fica 5 s na tela.
      final end = later != null ? ms(later) : ms(s) + 5000;
      out.add(
        Caption(
          number: out.length + 1,
          start: Duration(milliseconds: ms(s)),
          end: Duration(milliseconds: end),
          text: line,
        ),
      );
    }
    return out;
  }
}
