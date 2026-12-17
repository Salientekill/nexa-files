import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/ui/viewers/subtitle_files.dart';

void main() {
  test('ASS: tempos em centésimos, vírgula no texto, tags e \\N', () {
    const ass =
        '[Script Info]\r\nTitle: x\r\n\r\n[Events]\r\n'
        'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\r\n'
        'Dialogue: 0,0:00:01.50,0:00:03.00,Default,,0,0,0,,{\\i1}Olá,{\\i0} mundo\\Nlinha dois\r\n'
        'Comment: 0,0:00:02.00,0:00:04.00,Default,,0,0,0,,não mostra\r\n'
        'Dialogue: 0,0:00:00.20,0:00:01.00,Default,,0,0,0,,{\\an8}primeiro\r\n';
    final c = AssCaptionFile(ass).captions;
    expect(c.map((e) => e.text), ['primeiro', 'Olá, mundo\nlinha dois']);
    expect(c[1].start, const Duration(milliseconds: 1500));
    expect(c[1].end, const Duration(seconds: 3));
  });

  test('SMI: cada SYNC vai até o próximo, &nbsp; limpa a tela, dois idiomas fica o primeiro', () {
    const smi =
        '<SAMI><BODY>\n'
        '<SYNC Start=1000><P Class=PTCC>Oi<br>tudo bem?\n'
        '<SYNC Start=1000><P Class=ENCC>Hi\n'
        '<SYNC Start=2500><P Class=PTCC>&nbsp;\n'
        '<SYNC Start=4000><P Class=PTCC>Tchau &amp; até\n'
        '</BODY></SAMI>';
    final c = SmiCaptionFile(smi).captions;
    expect(c.map((e) => e.text), ['Oi\ntudo bem?', 'Tchau & até']);
    expect(c[0].start, const Duration(seconds: 1));
    expect(c[0].end, const Duration(milliseconds: 2500));
    expect(c[1].end, const Duration(seconds: 9));
  });
}
