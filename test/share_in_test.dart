import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/share_in.dart';

// "Salvar no Nexa" (texto compartilhado) e o seletor de arquivos (filtro por MIME).

void main() {
  group('textFileName', () {
    test('usa o assunto quando existe', () {
      expect(textFileName('corpo qualquer', subject: 'Lista de compras'), 'Lista de compras.txt');
    });

    test('sem assunto: primeiras seis palavras', () {
      expect(textFileName('  um dois\ntrês quatro cinco seis sete oito'), 'um dois três quatro cinco seis.txt');
    });

    test('tira caracteres proibidos, links e ponto final', () {
      final name = textFileName('a/b: c?', subject: 'Nota: "rascunho" https://x.com/y.');
      expect(name, 'Nota rascunho.txt');
      expect(validateName(name), isNull);
    });

    test('limita o tamanho', () {
      final name = textFileName('x' * 200);
      expect(name.length, lessThanOrEqualTo(64));
      expect(validateName(name), isNull);
    });

    test('só link ou vazio: data e hora', () {
      expect(textFileName('https://exemplo.com', now: DateTime(2026, 3, 4, 5, 6)), 'Texto 2026-03-04 0506.txt');
      expect(textFileName('   ', subject: '  ', now: DateTime(2026, 12, 12, 23, 59)), 'Texto 2026-12-12 2359.txt');
    });
  });

  group('sharedUrl', () {
    test('acha o link no meio do texto', () {
      expect(sharedUrl('Veja isto https://exemplo.com/v.mp4 agora')?.toString(), 'https://exemplo.com/v.mp4');
      expect(sharedUrl('http://192.168.0.2:8080/a')?.host, '192.168.0.2');
    });

    test('texto sem link ou com outro esquema', () {
      expect(sharedUrl('só um texto'), isNull);
      expect(sharedUrl('ftp://servidor/arquivo'), isNull);
      expect(sharedUrl('https://'), isNull);
    });
  });

  group('mimeAccepted', () {
    test('curingas e tipos exatos', () {
      expect(mimeAccepted('/a/foto.JPG', ['image/*']), isTrue);
      expect(mimeAccepted('/a/foto.jpg', ['*/*']), isTrue);
      expect(mimeAccepted('/a/doc.pdf', ['application/pdf']), isTrue);
      expect(mimeAccepted('/a/doc.pdf', ['image/*', 'video/*']), isFalse);
      expect(mimeAccepted('/a/musica.mp3', ['image/*', 'audio/*']), isTrue);
    });

    test('lista vazia aceita tudo; desconhecido só com */* ou octet-stream', () {
      expect(mimeAccepted('/a/x.qwerty', const []), isTrue);
      expect(mimeAccepted('/a/x.qwerty', ['*/*']), isTrue);
      expect(mimeAccepted('/a/x.qwerty', ['application/octet-stream']), isTrue);
      expect(mimeAccepted('/a/x.qwerty', ['text/*']), isFalse);
    });

    test('prefixo parcial não vale ("tex/*" não aceita text/plain)', () {
      expect(mimeAccepted('/a/f.txt', ['tex/*']), isFalse);
    });
  });
}
