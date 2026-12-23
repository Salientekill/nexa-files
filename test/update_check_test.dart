import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/update_check.dart';

void main() {
  test('compara versões numericamente', () {
    expect(isNewerVersion('v1.6.10', '1.6.9'), isTrue);
    expect(isNewerVersion('1.7.0', '1.6.9'), isTrue);
    expect(isNewerVersion('v1.6.1', '1.6.1'), isFalse);
    expect(isNewerVersion('1.6.0', '1.6.1'), isFalse);
    expect(isNewerVersion('2.0', '1.9.9'), isTrue);
    expect(isNewerVersion('1.6.2', '1.6.2+10'), isFalse);
  });

  test('escolhe o APK do processador', () {
    expect(apkAssetName(Abi.androidArm64), 'NexaFiles-arm64.apk');
    expect(apkAssetName(Abi.androidArm), 'NexaFiles-arm32.apk');
    expect(apkAssetName(Abi.androidX64), 'NexaFiles-x86_64.apk');
  });

  test('lê a soma do SHA256SUMS', () {
    const sums =
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa  NexaFiles-arm64.apk\n'
        'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB *NexaFiles-universal.apk\n';
    expect(checksumFor(sums, 'NexaFiles-arm64.apk'), 'a' * 64);
    expect(checksumFor(sums, 'NexaFiles-universal.apk'), 'b' * 64);
    expect(checksumFor(sums, 'NexaFiles-arm32.apk'), isNull);
  });

  test('interpreta a resposta da API de releases', () {
    final r = parseRelease({
      'tag_name': 'v1.7.0',
      'body': '## Novidades',
      'html_url': 'https://github.com/x/y/releases/tag/v1.7.0',
      'assets': [
        {'name': 'NexaFiles-arm64.apk', 'browser_download_url': 'https://example.com/a.apk', 'size': 10},
      ],
    });
    expect(r.version, '1.7.0');
    expect(r.asset('NexaFiles-arm64.apk')!.size, 10);
    expect(r.asset('nada'), isNull);
  });

  test('notas no idioma do app, sem a lista automática do GitHub', () {
    const auto = "\r\n\r\n## What's Changed\r\n* PR\r\n\r\n**Full Changelog**: https://x";
    const body = '## Novidades da 1.15\r\n- Escanear\r\n\r\n---\r\n\r\n# English\r\n\r\n## What’s new\r\n- Scan$auto';
    expect(releaseNotes(body, 'pt'), '## Novidades da 1.15\n- Escanear');
    expect(releaseNotes(body, 'en'), '## What’s new\n- Scan');
    expect(releaseNotes('## Só português$auto', 'en'), '## Só português', reason: 'versões antigas');
    expect(releaseNotes('', 'en'), '');
    // O arquivo que vai ser publicado segue o formato.
    final real = File('notas/v1.15.0.md').readAsStringSync();
    expect(releaseNotes(real, 'pt'), allOf(contains('Escanear'), isNot(contains('English')), isNot(contains('---'))));
    expect(releaseNotes(real, 'en'), allOf(contains('Scan document'), isNot(contains('Escanear'))));
  });
}
