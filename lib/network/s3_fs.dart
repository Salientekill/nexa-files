import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:xml/xml.dart';

import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'remote_fs.dart';
import 'remote_stream.dart';
import 'sftp_webdav.dart' show rangeHeader, rangeStart;

// Armazenamento compatível com S3 (Amazon S3, Cloudflare R2, Backblaze B2, Wasabi, MinIO…).
// Assinatura AWS Signature V4 feita aqui (o pacote "minio" exige uma versão antiga do xml).
// Caminhos remotos: "/" lista os buckets; "/bucket/pasta/arquivo" dentro deles.

const emptySha256 = 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
const unsignedPayload = 'UNSIGNED-PAYLOAD';

String _two(int n) => n.toString().padLeft(2, '0');

String amzDate(DateTime t) {
  final u = t.toUtc();
  return '${u.year}${_two(u.month)}${_two(u.day)}T${_two(u.hour)}${_two(u.minute)}${_two(u.second)}Z';
}

final _unreserved = RegExp(r'[A-Za-z0-9\-_.~]');

/// Codificação de URI da AWS: tudo exceto A-Z a-z 0-9 - _ . ~ (e "/" no caminho).
String awsEncode(String s, {bool keepSlash = false}) {
  final out = StringBuffer();
  for (final b in utf8.encode(s)) {
    final c = String.fromCharCode(b);
    if (_unreserved.hasMatch(c) || (keepSlash && c == '/')) {
      out.write(c);
    } else {
      out.write('%${b.toRadixString(16).toUpperCase().padLeft(2, '0')}');
    }
  }
  return out.toString();
}

/// Cabeçalho Authorization da SigV4. [headers] em minúsculas, incluindo host, x-amz-date e
/// x-amz-content-sha256. [path] já codificado.
String sigV4Authorization({
  required String method,
  required String path,
  required Map<String, String> query,
  required Map<String, String> headers,
  required String payloadHash,
  required String accessKey,
  required String secretKey,
  required String region,
  required String date, // AAAAMMDDTHHMMSSZ
  String service = 's3',
}) {
  final q = query.entries.map((e) => '${awsEncode(e.key)}=${awsEncode(e.value)}').toList()..sort();
  final names = headers.keys.map((k) => k.toLowerCase()).toList()..sort();
  final canonicalHeaders = names.map((n) => '$n:${headers[n]!.trim()}\n').join();
  final signed = names.join(';');
  final canonical = [method, path, q.join('&'), canonicalHeaders, signed, payloadHash].join('\n');
  final day = date.substring(0, 8);
  final scope = '$day/$region/$service/aws4_request';
  final toSign = ['AWS4-HMAC-SHA256', date, scope, sha256.convert(utf8.encode(canonical)).toString()].join('\n');
  List<int> hmac(List<int> key, String msg) => Hmac(sha256, key).convert(utf8.encode(msg)).bytes;
  final kDate = hmac(utf8.encode('AWS4$secretKey'), day);
  final kSigning = hmac(hmac(hmac(kDate, region), service), 'aws4_request');
  final signature = Hmac(sha256, kSigning).convert(utf8.encode(toSign)).toString();
  return 'AWS4-HMAC-SHA256 Credential=$accessKey/$scope, SignedHeaders=$signed, Signature=$signature';
}

/// Região a partir do endereço (s3.sa-east-1.amazonaws.com, s3.us-west-004.backblazeb2.com…).
String s3RegionOf(String host) {
  final m = RegExp(r's3[.-]([a-z0-9-]+)\.(amazonaws\.com|backblazeb2\.com|wasabisys\.com)').firstMatch(host);
  if (m != null && m.group(1) != 'external-1') return m.group(1)!;
  if (host.endsWith('r2.cloudflarestorage.com')) return 'auto';
  return 'us-east-1';
}

class S3Fs implements RemoteFs, RangeReader {
  /// [endpoint] pode trazer o bucket no caminho (https://conta.r2.cloudflarestorage.com/meu-bucket):
  /// aí a raiz já é o bucket, útil para chaves restritas a um bucket, que não podem listar todos.
  factory S3Fs({required String endpoint, required String accessKey, required String secretKey, String? region}) {
    final uri = Uri.parse(endpoint.contains('://') ? endpoint : 'https://$endpoint');
    final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    return S3Fs._(
      uri.replace(path: ''),
      segs.isEmpty ? null : segs.first,
      accessKey,
      secretKey,
      region ?? s3RegionOf(uri.host),
    );
  }

  S3Fs._(this._base, this.fixedBucket, this.accessKey, this.secretKey, this.region);

  final Uri _base;
  final String? fixedBucket;
  final String accessKey, secretKey, region;

  String _entryPath(String bucket, String key) => fixedBucket != null ? '/$key' : '/$bucket/$key';
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);

  /// "/bucket/a/b" -> (bucket, "a/b").
  (String, String) _split(String path) {
    final parts = path.split('/').where((s) => s.isNotEmpty).toList();
    if (fixedBucket != null) return (fixedBucket!, parts.join('/'));
    if (parts.isEmpty) return ('', '');
    return (parts.first, parts.skip(1).join('/'));
  }

  Future<HttpClientResponse> _send(
    String method,
    String bucket,
    String key, {
    Map<String, String> query = const {},
    Stream<List<int>>? body,
    int? length,
    Map<String, String> amzHeaders = const {}, // x-amz-* extras (assinados), ex.: x-amz-copy-source
    Map<String, String> headers = const {}, // fora da assinatura, ex.: range
  }) async {
    final path =
        '/${[if (bucket.isNotEmpty) bucket, if (key.isNotEmpty) key].map((s) => awsEncode(s, keepSlash: true)).join('/')}';
    final date = amzDate(DateTime.now());
    final payload = body == null ? emptySha256 : unsignedPayload;
    final host = _base.hasPort ? '${_base.host}:${_base.port}' : _base.host;
    final signed = {'host': host, 'x-amz-date': date, 'x-amz-content-sha256': payload, ...amzHeaders};
    final auth = sigV4Authorization(
      method: method,
      path: path.isEmpty ? '/' : path,
      query: query,
      headers: signed,
      payloadHash: payload,
      accessKey: accessKey,
      secretKey: secretKey,
      region: region,
      date: date,
    );
    final q = query.entries.map((e) => '${awsEncode(e.key)}=${awsEncode(e.value)}').join('&');
    final uri = Uri.parse('${_base.scheme}://$host${path.isEmpty ? '/' : path}${q.isEmpty ? '' : '?$q'}');
    final req = await _client.openUrl(method, uri);
    req.headers
      ..set('x-amz-date', date)
      ..set('x-amz-content-sha256', payload)
      ..set('authorization', auth);
    amzHeaders.forEach(req.headers.set);
    headers.forEach(req.headers.set);
    if (body != null) {
      req.contentLength = length ?? -1;
      await req.addStream(body);
    } else {
      req.contentLength = 0;
    }
    final res = await req.close();
    if (res.statusCode >= 300) {
      final text = await utf8.decoder.bind(res).join();
      final code = RegExp(r'<Code>([^<]+)</Code>').firstMatch(text)?.group(1) ?? 'HTTP ${res.statusCode}';
      throw FileSystemException('S3: $code', '/$bucket/$key');
    }
    return res;
  }

  @override
  Future<List<RemoteEntry>> list(String path) async {
    final (bucket, key) = _split(path);
    if (bucket.isEmpty) {
      final xml = XmlDocument.parse(await utf8.decoder.bind(await _send('GET', '', '')).join());
      return [
        for (final b in xml.findAllElements('Bucket'))
          RemoteEntry(path: '/${b.getElement('Name')!.innerText}', isDir: true),
      ];
    }
    final prefix = key.isEmpty ? '' : '$key/';
    final out = <RemoteEntry>[];
    String? token;
    do {
      final res = await _send(
        'GET',
        bucket,
        '',
        query: {'list-type': '2', 'delimiter': '/', 'prefix': prefix, 'continuation-token': ?token},
      );
      final xml = XmlDocument.parse(await utf8.decoder.bind(res).join());
      for (final p in xml.findAllElements('CommonPrefixes')) {
        final k = p.getElement('Prefix')!.innerText;
        out.add(RemoteEntry(path: _entryPath(bucket, k.substring(0, k.length - 1)), isDir: true));
      }
      for (final c in xml.findAllElements('Contents')) {
        final k = c.getElement('Key')!.innerText;
        if (k == prefix) continue; // marcador da própria "pasta"
        out.add(
          RemoteEntry(
            path: _entryPath(bucket, k),
            isDir: false,
            size: int.tryParse(c.getElement('Size')?.innerText ?? '') ?? 0,
            modified: DateTime.tryParse(c.getElement('LastModified')?.innerText ?? ''),
          ),
        );
      }
      final truncated = xml.findAllElements('IsTruncated').firstOrNull?.innerText == 'true';
      token = truncated ? xml.findAllElements('NextContinuationToken').firstOrNull?.innerText : null;
    } while (token != null);
    return out;
  }

  @override
  Future<void> download(RemoteEntry entry, String localDir, {OnBytes? onBytes, bool resume = false}) async {
    final (bucket, key) = _split(entry.path);
    await saveRemote(
      entry,
      localDir,
      resume: resume,
      onBytes: onBytes,
      open: (offset) async => rangeStart(await _send('GET', bucket, key, headers: rangeHeader(offset)), offset),
    );
  }

  @override
  Future<Stream<List<int>>> readRange(RemoteEntry entry, int start, int end) async {
    final (bucket, key) = _split(entry.path);
    return partialBody(await _send('GET', bucket, key, headers: rangeOf(start, end)), start);
  }

  @override
  Future<void> upload(String localFile, String remoteDir, {String? name, OnBytes? onBytes}) async {
    final (bucket, key) = _split(remoteJoin(remoteDir, name ?? baseName(localFile)));
    if (bucket.isEmpty || key.isEmpty) throw FileSystemException(currentL10n.networkS3OpenBucket);
    final f = File(localFile);
    await (await _send(
      'PUT',
      bucket,
      key,
      body: counted(f.openRead(), onBytes),
      length: await f.length(),
    )).drain<void>();
  }

  @override
  Future<void> mkdir(String path) async {
    final (bucket, key) = _split(path);
    if (key.isEmpty) {
      await (await _send('PUT', bucket, '')).drain<void>(); // cria o bucket
    } else {
      await (await _send('PUT', bucket, '$key/', body: const Stream.empty(), length: 0)).drain<void>();
    }
  }

  @override
  Future<void> delete(RemoteEntry entry) async {
    final (bucket, key) = _split(entry.path);
    if (entry.isDir && key.isNotEmpty) {
      for (final e in await list(entry.path)) {
        await delete(e);
      }
      try {
        await (await _send('DELETE', bucket, '$key/')).drain<void>();
      } on FileSystemException {
        // pasta "virtual" sem marcador: nada a apagar
      }
      return;
    }
    await (await _send('DELETE', bucket, key)).drain<void>();
  }

  /// S3 não renomeia: copia para a chave nova e apaga a antiga. Pastas exigiriam copiar tudo, então só arquivos.
  @override
  Future<void> rename(RemoteEntry entry, String newName) async {
    if (entry.isDir) throw FileSystemException(currentL10n.networkS3RenameFilesOnly);
    final (bucket, key) = _split(entry.path);
    final (_, target) = _split(remoteJoin(remoteParent(entry.path), newName));
    final source = awsEncode('/$bucket/$key', keepSlash: true);
    final res = await _send(
      'PUT',
      bucket,
      target,
      body: const Stream.empty(),
      length: 0,
      amzHeaders: {'x-amz-copy-source': source},
    );
    // A cópia pode falhar com HTTP 200 e <Error> no corpo: só apaga o original se ela deu certo.
    if ((await utf8.decoder.bind(res).join()).contains('<Error>')) {
      throw FileSystemException(currentL10n.networkS3CopyFailed, entry.path);
    }
    await (await _send('DELETE', bucket, key)).drain<void>();
  }

  @override
  Future<void> close() async => _client.close(force: true);
}
