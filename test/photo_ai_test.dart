import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/photo_ai.dart';

void main() {
  test('área em volta do que será apagado fica dentro da foto, com contexto', () {
    const photo = Size(4000, 3000);
    expect(eraseArea(const Rect.fromLTWH(2000, 1500, 100, 100), photo).size, const Size(512, 512));
    final corner = eraseArea(const Rect.fromLTWH(0, 0, 600, 100), photo);
    expect(corner, const Rect.fromLTWH(0, 0, 1200, 1200));
    final end = eraseArea(const Rect.fromLTWH(3900, 2900, 100, 100), photo);
    expect((end.right, end.bottom), (4000, 3000));
    expect(eraseArea(const Rect.fromLTWH(10, 10, 20, 20), const Size(300, 200)), const Rect.fromLTWH(0, 0, 300, 200));
  });

  test('entrada do recorte: canais separados e foto preta não divide por zero', () {
    final one = cutoutInput(Uint8List.fromList([255, 0, 0, 255, 0, 0, 255, 255]));
    expect(one.length, 6);
    expect(one[0], closeTo((1 - .485) / .229, 1e-5)); // vermelho do 1º ponto
    expect(one[5], closeTo((1 - .406) / .225, 1e-5)); // azul do 2º
    expect(cutoutInput(Uint8List(8)).every((v) => v.isFinite), isTrue);
  });

  test('máscara: fundo some, pessoa fica inteira; saída toda igual não quebra', () {
    final m = cutoutMask([0, .1, .5, .9, 1]);
    expect([for (var i = 3; i < m.length; i += 4) m[i]], [0, 0, 128, 255, 255]);
    expect(cutoutMask([.3, .3]).length, 8);
  });
}
