import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/ui/browser/entry_actions.dart' show isMpegTs;

void main() {
  test('.ts: vídeo MPEG-TS pelo byte 0x47 a cada 188; TypeScript não', () {
    final dir = Directory.systemTemp.createTempSync('ts_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final video = File('${dir.path}/a.ts')..writeAsBytesSync(List.generate(376, (i) => i % 188 == 0 ? 0x47 : 0));
    final code = File('${dir.path}/b.ts')..writeAsStringSync('export const x = 1;\n' * 20);
    expect(isMpegTs(video.path), isTrue);
    expect(isMpegTs(code.path), isFalse);
    expect(isMpegTs('${dir.path}/nao-existe.ts'), isFalse);
  });
}
