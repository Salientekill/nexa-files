import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/batch_rename.dart';
import 'package:nexa_files/core/downloader.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/text_encoding.dart';
import 'package:nexa_files/ui/browser/browser_controller.dart' show pinnedFirst;

void main() {
  group('renomear com modelo', () {
    final names = ['Foto.JPG', 'praia sol.png', 'leia-me'];

    test('nome, contador com zeros, data e extensão', () {
      final plan = planRename(
        names,
        const TemplateRule('{data}_{nome}_{n} ({ext})', start: 7, pad: 3),
        dates: List.filled(3, DateTime(2024, 3, 9)),
      );
      expect(plan.map((p) => p.$1), [
        '2024-03-09_Foto_007 (JPG).JPG',
        '2024-03-09_praia sol_008 (png).png',
        '2024-03-09_leia-me_009 ()',
      ]);
    });

    test('caixa e troca de extensão', () {
      expect(
        planRename(names, const TemplateRule('{nome}', nameCase: NameCase.upper, newExt: '.webp')).map((p) => p.$1),
        ['FOTO.webp', 'PRAIA SOL.webp', 'LEIA-ME.webp'],
      );
      expect(planRename(['a b.txt'], const TemplateRule('{nome}', nameCase: NameCase.title)).single.$1, 'A B.txt');
      expect(planRename(['x.tar'], const TemplateRule('{nome}', newExt: '')).single.$1, 'x');
    });

    test('nomes repetidos viram erro', () {
      final plan = planRename(['a.txt', 'b.txt'], const TemplateRule('mesmo'));
      expect(plan.every((p) => p.$2 == 'Nome repetido'), isTrue);
    });
  });

  group('codificação', () {
    test('BOM e UTF-8 sem BOM', () {
      expect(detectEncoding(Uint8List.fromList([0xEF, 0xBB, 0xBF, 0x41])), (TextEnc.utf8, true));
      expect(detectEncoding(Uint8List.fromList([0xFF, 0xFE, 0x41, 0])), (TextEnc.utf16le, true));
      expect(detectEncoding(Uint8List.fromList([0xFE, 0xFF, 0, 0x41])), (TextEnc.utf16be, true));
      expect(detectEncoding(Uint8List.fromList(utf8.encode('ação'))), (TextEnc.utf8, false));
      // "ação" em Latin-1 não é UTF-8 válido.
      expect(detectEncoding(Uint8List.fromList(latin1.encode('ação'))), (TextEnc.win1252, false));
    });

    test('ida e volta em cada codificação', () {
      for (final enc in TextEnc.values) {
        const text = 'Olá, ação\nfim';
        final bytes = encodeText(text, enc);
        expect(decodeText(bytes, enc), text, reason: enc.label);
      }
      expect(decodeText(encodeText('€ “x”', TextEnc.win1252), TextEnc.win1252), '€ “x”');
      expect(encodeText('A', TextEnc.utf8, bom: true), [0xEF, 0xBB, 0xBF, 0x41]);
    });

    test('caractere fora da codificação falha em vez de corromper', () {
      expect(() => encodeText('€', TextEnc.latin1), throwsFormatException);
      expect(() => encodeText('日本', TextEnc.win1252), throwsFormatException);
    });
  });

  test('substituir com regex expande grupos', () {
    expect(regexReplaceAll('2024-03-09', RegExp(r'(\d+)-(\d+)-(\d+)'), r'$3/$2/$1'), '09/03/2024');
    expect(regexReplaceAll('ab', RegExp('a'), r'[$&] $$ $9'), r'[a] $ $9b');
  });

  test('fixados primeiro, mantendo a ordem', () {
    FsEntry e(String p) => FsEntry(path: p, isDir: false, size: 0, modified: DateTime(2020));
    final list = [e('/a'), e('/b'), e('/c')];
    expect(pinnedFirst(list, ['/c', '/x']).map((x) => x.path), ['/c', '/a', '/b']);
    expect(pushRecent(['/a', '/b'], '/b', 2), ['/b', '/a']);
  });

  test('nome escolhido no downloader não sai da pasta', () {
    expect(DownloadTask.safeName('../../etc/passwd'), '.._.._etc_passwd');
    expect(DownloadTask.safeName('a:b?.zip'), 'a_b_.zip');
    expect(DownloadTask.safeName('  '), 'download');
  });
}
