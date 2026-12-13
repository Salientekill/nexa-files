import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/format.dart';
import 'package:nexa_files/l10n/l10n.dart';

Map<String, dynamic> _arb(String lang) =>
    jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;

/// Nomes de placeholders usados numa mensagem ICU: `{nome}` e `{nome, plural|select, ...}`.
Set<String> _placeholders(String msg) => {for (final m in RegExp(r'\{(\w+)[},]').allMatches(msg)) m.group(1)!};

void main() {
  tearDown(() => appLocale = const Locale('pt'));

  test('pt e en têm as mesmas chaves e os mesmos placeholders', () {
    final pt = _arb('pt'), en = _arb('en');
    final ptKeys = pt.keys.where((k) => !k.startsWith('@')).toSet();
    final enKeys = en.keys.where((k) => !k.startsWith('@')).toSet();
    expect(enKeys.difference(ptKeys), isEmpty, reason: 'só no inglês');
    expect(ptKeys.difference(enKeys), isEmpty, reason: 'faltam no inglês');
    for (final k in ptKeys) {
      final declared = ((pt['@$k'] as Map?)?['placeholders'] as Map?)?.keys.toSet() ?? <String>{};
      expect(_placeholders(pt[k] as String), declared, reason: 'pt: $k');
      expect(_placeholders(en[k] as String), declared, reason: 'en: $k');
    }
  });

  test('plurais: zero e milhar seguem o idioma', () {
    final pt = lookupAppLocalizations(const Locale('pt')), en = lookupAppLocalizations(const Locale('en'));
    expect(pt.nFiles(0), '0 arquivos');
    expect(pt.nFiles(1), '1 arquivo');
    expect(pt.nFiles(1234), '1.234 arquivos');
    expect(en.nFiles(1), '1 file');
    expect(en.nFiles(1234), '1,234 files');
  });

  test('números e datas seguem o idioma', () {
    final d = DateTime(2026, 3, 12, 14, 5);
    expect(formatBytes(1536), '1,5 KB');
    expect(formatDate(d), '12/03/2026 14:05');
    appLocale = const Locale('en');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatCount(1234567), '1,234,567');
    expect(formatDate(d), '03/12/2026 14:05');
    expect(formatRelativeDate(d, now: d), 'Today 14:05');
  });

  test('automático usa o primeiro idioma do sistema que o app tem', () {
    expect(resolveAppLocale('', const [Locale('fr'), Locale('en', 'US')]), const Locale('en'));
    expect(resolveAppLocale('', const [Locale('de')]), const Locale('pt'));
    expect(resolveAppLocale('en', const [Locale('pt', 'BR')]), const Locale('en'));
  });
}
