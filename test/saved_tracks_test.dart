import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/ui/viewers/video_tracks.dart';

void main() {
  const t = MediaTracks(audio: ['A', 'B'], subtitles: ['X']);

  test('usa a escolha salva quando as faixas ainda existem', () {
    expect(t.saved([1, 0], hasExternal: false), (1, 0));
    expect(t.saved([0, subtitleOff], hasExternal: false), (0, subtitleOff));
    expect(t.saved([1, subtitleExternal], hasExternal: true), (1, subtitleExternal));
  });

  test('ignora escolha que não serve mais', () {
    expect(t.saved(null, hasExternal: false), isNull);
    expect(t.saved([2, 0], hasExternal: false), isNull); // áudio sumiu
    expect(t.saved([0, 1], hasExternal: false), isNull); // legenda sumiu
    expect(t.saved([0, subtitleExternal], hasExternal: false), isNull); // .srt apagado
    expect(t.saved([0], hasExternal: false), isNull); // arquivo danificado
  });
}
