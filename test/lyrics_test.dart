import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/lyrics.dart';

void main() {
  test('LRC: tempos, vários tempos por linha, offset e metadados', () {
    final l = parseLyrics('[ar:Banda]\n[offset:+500]\n[00:01.50]Um\n[00:10.00][00:03]Refrão\n[00:05.2]Dois');
    expect([for (final x in l) x.text], ['Um', 'Refrão', 'Dois', 'Refrão']);
    expect([for (final x in l) x.at!.inMilliseconds], [1000, 2500, 4700, 9500]);
    expect(lyricIndexAt(l, const Duration(seconds: 3)), 1);
    expect(lyricIndexAt(l, Duration.zero), -1);
  });

  test('sem tempos vira letra simples', () {
    final l = parseLyrics('Linha 1\r\nLinha 2\n');
    expect([for (final x in l) x.text], ['Linha 1', 'Linha 2']);
    expect(l.first.at, isNull);
    expect(parseLyrics('  \n'), isEmpty);
  });
}
