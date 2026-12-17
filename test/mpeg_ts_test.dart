import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/file_kinds.dart';
import 'package:nexa_files/ui/browser/entry_actions.dart' show isLocalHls;

void main() {
  test('.ts: vídeo MPEG-TS pelo byte 0x47 a cada 188; TypeScript não', () {
    final dir = Directory.systemTemp.createTempSync('ts_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final video = File('${dir.path}/a.ts')..writeAsBytesSync(List.generate(376, (i) => i % 188 == 0 ? 0x47 : 0));
    final code = File('${dir.path}/b.ts')..writeAsStringSync('export const x = 1;\n' * 20);
    expect(isMpegTs(video.path), isTrue);
    expect(isMpegTs(code.path), isFalse);
    expect(isMpegTs('${dir.path}/nao-existe.ts'), isFalse);
    expect(FileKind.ofFile(video.path), FileKind.video);
    expect(FileKind.ofFile(code.path), FileKind.code);
  });

  test('.m3u8: só HLS com pedaços locais abre no player', () {
    final dir = Directory.systemTemp.createTempSync('hls_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File p(String n, String t) => File('${dir.path}/$n')..writeAsStringSync(t);
    expect(isLocalHls(p('a.m3u8', '#EXTM3U\n#EXT-X-TARGETDURATION:2\n#EXTINF:2,\nindex0.ts\n').path), isTrue);
    expect(isLocalHls(p('b.m3u8', '#EXTM3U\n#EXT-X-TARGETDURATION:2\nhttps://x.y/0.ts\n').path), isFalse);
    expect(isLocalHls(p('iptv.m3u8', '#EXTM3U\n#EXTINF:-1,Canal\nhttp://x.y/1\n').path), isFalse);
    expect(isLocalHls('${dir.path}/nao-existe.m3u8'), isFalse);
  });
}
