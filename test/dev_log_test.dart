import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/perf_log.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('modo desenvolvedor só grava quando ligado e vai junto na exportação', () async {
    final tmp = await Directory.systemTemp.createTemp('devlog');
    final print = debugPrint, onError = FlutterError.onError;
    final log = PerfLog.instance..start(tmp.path);
    debugPrint = print; // start() troca os dois; o flutter_test exige que voltem ao original
    FlutterError.onError = onError;

    log.dev('linha-antes');
    log.setDev(true);
    log.dev('linha-depois');
    log.setDev(false);
    final out = await File(await log.export(tmp.path)).readAsString();

    expect(out, contains('===== dev.log ====='));
    expect(out, contains('linha-depois'));
    expect(out, isNot(contains('linha-antes')));
    await tmp.delete(recursive: true);
  });
}
