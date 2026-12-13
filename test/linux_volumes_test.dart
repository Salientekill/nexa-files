import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/platform_bridge.dart';

void main() {
  test('Linux: pasta do usuário com o espaço do disco certo e só os discos montados', () {
    final v = parseLinuxVolumes('''
    1B-blocks        Avail Mounted on
 500000000000 200000000000 /
   1000000000   1000000000 /run
 900000000000 300000000000 /home
  32000000000  10000000000 /media/ana/Pen Drive
''', '/home/ana');
    expect(
      [for (final x in v) (x.path, x.total, x.free)],
      [('/home/ana', 900000000000, 300000000000), ('/media/ana/Pen Drive', 32000000000, 10000000000)],
    );
  });
}
