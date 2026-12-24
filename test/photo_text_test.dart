import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/photo_text.dart';
import 'package:nexa_files/core/text_finds.dart';

TextLine line(String text, double x, double y, {double w = 100, double h = 20, double angle = 0}) {
  final u = Offset(cos(angle), sin(angle)), v = Offset(-u.dy, u.dx);
  final o = u * x + v * y;
  return TextLine([o, o + u * w, o + u * w + v * h, o + v * h], text, 1);
}

/// Acha as manchas escuras da foto e "lê" sempre a mesma letra; anota como cada faixa chegou.
class FakeEngine implements TextEngine {
  FakeEngine(this.score);
  final double Function(Float32List strip, int w) score;
  int reads = 0;

  @override
  Future<List<num>> detect(Float32List input, int h, int w) async => [
    for (var i = 0; i < w * h; i++) input[i] < 0 ? 1.0 : 0.0,
  ];

  @override
  Future<List<num>> read(Float32List input, int w) async {
    reads++;
    const classes = 838;
    final out = Float32List(classes * 4), s = score(input, w);
    out[11] = s; // A
    out[classes] = s; // vazio
    out[classes * 2 + 11] = s; // A
    out[classes * 3 + 11] = s; // repetida: é a mesma letra
    return out;
  }

  @override
  Future<void> close() async {}
}

Future<Image> photo(void Function(Canvas c) paint, {int w = 640, int h = 320}) {
  final r = PictureRecorder();
  final c = Canvas(r)..drawColor(const Color(0xFFFFFFFF), BlendMode.src);
  paint(c);
  return r.endRecording().toImage(w, h);
}

final black = Paint()..color = const Color(0xFF000000);

void main() {
  test('menor retângulo segue a inclinação e mantém o canto de cima à esquerda', () {
    for (final deg in [0, 20, -30]) {
      final a = deg * pi / 180, l = line('', 50, 40, w: 200, angle: a);
      final box = smallestBox([...l.corners, l.center]);
      for (var i = 0; i < 4; i++) {
        expect((box[i] - l.corners[i]).distance, lessThan(.01), reason: '$deg graus, canto $i');
      }
    }
  });

  test('manchas: ignora sujeira e ponto fraco, e devolve a folga das letras', () {
    const w = 100, h = 60;
    final map = List<num>.filled(w * h, 0);
    void fill(int x, int y, int bw, int bh, double v) {
      for (var j = y; j < y + bh; j++) {
        map.fillRange(j * w + x, j * w + x + bw, v);
      }
    }

    fill(10, 20, 60, 8, .9);
    fill(80, 5, 2, 2, .9); // sujeira
    fill(10, 45, 60, 8, .4); // fraco demais
    final box = findBoxes(map, w, h).single;
    expect(box[0].dx, lessThan(10));
    expect(box[0].dy, lessThan(20));
    expect(box[2].dx, greaterThan(70));
    expect(box[2].dy, greaterThan(28));
  });

  test('letras: junta as repetidas, tira os vazios e conserta o cifrão', () {
    const classes = 838;
    List<num> say(List<int> steps) {
      final out = List<num>.filled(steps.length * classes, 0);
      for (final (i, s) in steps.indexed) {
        out[i * classes + s] = 1;
      }
      return out;
    }

    expect(decodeText(say([0, 11, 11, 0, 11, 837, 12, 837, 837])).$1, 'AA B');
    expect(decodeText(say([0, 0])), ('', 0));
    // R S espaço 8 , 5 0
    final comma = 1 + List.generate(836, (i) => decodeText(say([i + 1])).$1).indexOf(',');
    expect(decodeText(say([28, 29, 837, 9, comma, 6, 1])).$1, r'R$ 8,50');
    expect(decodeText(say([28, 29, 837, 9, 6, 1])).$1, 'RS 850', reason: 'sem centavos pode ser outra coisa');
  });

  test('ordem de leitura: fileiras, colunas e parágrafos, também na foto torta', () {
    for (final a in [0.0, .12, pi / 2, pi]) {
      final lines = [
        line('Total', 0, 100, angle: a),
        line(r'R$ 9,00', 300, 103, angle: a),
        line('Título', 0, 0, angle: a),
        line('de novo', 0, 26, angle: a),
        line('meio', 105, 26, w: 40, angle: a),
      ];
      expect(joinLines(lines), 'Título\nde novo meio\n\nTotal  R\$ 9,00', reason: 'ângulo $a');
    }
    expect(joinLines(const []), '');
  });

  test('foto: acha as linhas, lê na ordem e devolve a posição na foto', () async {
    final img = await photo((c) {
      c
        ..drawRect(const Rect.fromLTWH(60, 200, 300, 20), black)
        ..drawRect(const Rect.fromLTWH(60, 60, 200, 20), black);
    });
    final lines = await readPhotoText(img, FakeEngine((_, _) => .95));
    expect(lines.map((l) => l.text), ['AA', 'AA']);
    expect(lines.first.center.dy, closeTo(70, 3));
    expect(lines.last.center.dx, closeTo(210, 3));
    img.dispose();
  });

  test('foto deitada: lê de lado; de cabeça para baixo: escolhe o sentido com a melhor nota', () async {
    final side = await photo((c) => c.drawRect(const Rect.fromLTWH(100, 40, 20, 240), black));
    final wide = <int>[];
    final a = await readPhotoText(
      side,
      FakeEngine((_, w) {
        wide.add(w);
        return .95;
      }),
    );
    expect(wide.every((w) => w > stripHeight * 3), isTrue, reason: 'a faixa chega deitada ao leitor');
    expect(a.single.angle.abs(), closeTo(pi / 2, .01));

    // Mais escuro no fim da faixa = de cabeça para baixo.
    final flipped = await photo((c) {
      c
        ..drawRect(const Rect.fromLTWH(60, 100, 300, 20), Paint()..color = const Color(0xFF707070))
        ..drawRect(const Rect.fromLTWH(60, 100, 150, 20), black);
    });
    double mean(Float32List s, int w, int from) {
      var sum = 0.0;
      for (var x = from; x < from + w ~/ 4; x++) {
        sum += s[24 * w + x];
      }
      return sum;
    }

    final b = await readPhotoText(
      flipped,
      FakeEngine((s, w) => mean(s, w, w ~/ 8) > mean(s, w, w * 5 ~/ 8) ? .95 : .6),
    );
    expect(b.single.angle.abs(), closeTo(pi, .01));
    side.dispose();
    flipped.dispose();
  });

  test('sem texto, com nota baixa ou cancelada: lista vazia', () async {
    final blank = await photo((_) {});
    final engine = FakeEngine((_, _) => .95);
    expect(await readPhotoText(blank, engine), isEmpty);
    expect(engine.reads, 0);
    final one = await photo((c) => c.drawRect(const Rect.fromLTWH(60, 60, 200, 20), black));
    expect(await readPhotoText(one, FakeEngine((_, _) => .3)), isEmpty);
    expect(await readPhotoText(one, engine, cancelled: () => true), isEmpty);
    blank.dispose();
    one.dispose();
  });

  group('atalhos', () {
    List<String> find(FindKind k, String text) => [
      for (final f in findInText(text))
        if (f.kind == k) f.value,
    ];

    // Exemplo público da FEBRABAN/Banco do Brasil e uma conta montada para o teste.
    const slip = '00190500954014481606906809350314337370000000100';
    test('boleto: só com os dígitos conferindo, partido em linhas ou com pontos', () {
      expect(isBankSlip(slip), isTrue);
      expect(find(FindKind.boleto, 'Pague:\n00190.50095 40144.816069\n06809.350314 3 37370000000100'), [slip]);
      expect(find(FindKind.boleto, 'Nº 12 00190.50095 40144.816069 06809.350314 3 37370000000100'), [slip]);
      for (var i = 0; i < slip.length; i++) {
        final wrong = slip.replaceRange(i, i + 1, '${(int.parse(slip[i]) + 1) % 10}');
        expect(isBankSlip(wrong), isFalse, reason: 'algarismo $i lido errado');
      }
    });

    test('conta de consumo, nos dois tipos de dígito', () {
      const ten = '836200000005667800481000180975657313001589636081';
      expect(isBillCode(ten), isTrue);
      expect(find(FindKind.boleto, '83620000000-5 66780048100-0 18097565731-3 00158963608-1'), [ten]);
      expect(isBillCode(ten.replaceRange(20, 21, '5')), isFalse);
      expect(isBillCode('9$ten'.substring(0, 48)), isFalse);
    });

    test('telefone com DDD; data, preço e CPF não são telefone', () {
      expect(find(FindKind.phone, 'Fale (11) 5555-0142 ou 11 95555-0142'), ['1155550142', '11955550142']);
      expect(find(FindKind.phone, '+55 (21) 95555 0142'), ['+5521955550142']);
      expect(find(FindKind.phone, 'SAC 0800 555 0142'), ['08005550142']);
      expect(
        find(FindKind.phone, r'10/01/2027 R$ 1.486,20 123.456.789-09 5555-0142 00190.50095 40144.816069'),
        isEmpty,
      );
    });

    test('link e e-mail, sem a pontuação do fim', () {
      expect(find(FindKind.link, 'Veja www.exemplo.com.br/a, ou https://b.com.'), [
        'https://www.exemplo.com.br/a',
        'https://b.com',
      ]);
      expect(find(FindKind.email, 'fale: a.b@exemplo.com.br.'), ['a.b@exemplo.com.br']);
      expect(findInText('texto comum, sem nada'), isEmpty);
    });
  });
}
