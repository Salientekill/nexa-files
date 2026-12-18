import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/saf.dart';

void main() {
  test('caminho vira id de documento do SAF', () {
    expect(safDocId('/storage/emulated/0/Android/data'), 'primary:Android/data');
    expect(safDocId('/sdcard/Android/obb/com.x/main.obb'), 'primary:Android/obb/com.x/main.obb');
    expect(safDocId('/storage/ABCD-1234/Android/data/com.x/'), 'ABCD-1234:Android/data/com.x');
    expect(safDocId('/storage/emulated/0/Android/media/com.x'), isNull);
    expect(safDocId('/storage/emulated/0/Android/database'), isNull);
    expect(safDocId('/storage/emulated/0/DCIM'), isNull);
  });

  test('pasta do app e raiz', () {
    expect(safAppDocId('/sdcard/Android/data/com.x/files/a.txt'), 'primary:Android/data/com.x');
    expect(safAppDocId('/sdcard/Android/data'), 'primary:Android/data');
    expect(isSafRoot('/sdcard/Android/obb'), isTrue);
    expect(isSafRoot('/sdcard/Android/obb/com.x'), isFalse);
  });

  test('acha a pasta liberada que cobre o caminho', () {
    const grants = ['primary:Android/data/com.a', 'primary:Android/obb'];
    expect(treeCovering('primary:Android/data/com.a/files', grants), 'primary:Android/data/com.a');
    expect(treeCovering('primary:Android/data/com.a', grants), 'primary:Android/data/com.a');
    expect(treeCovering('primary:Android/data/com.ab', grants), isNull); // prefixo sem ser subpasta
    expect(treeCovering('primary:Android/obb/com.z', grants), 'primary:Android/obb');
    expect(treeCovering('primary:Android/data', grants), isNull);
  });
}
