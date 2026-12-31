import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'fs.dart';
import '../l10n/l10n.dart';

// Atualizações pelas Releases do GitHub: compara a tag mais recente com a versão instalada e,
// no Android, baixa o APK do processador do aparelho conferindo o SHA-256 publicado na release.

const updateRepo = 'Salientekill/nexa-files';
const _checkEvery = Duration(hours: 12);

class ReleaseAsset {
  const ReleaseAsset(this.name, this.url, this.size);
  final String name;
  final Uri url;
  final int size;
}

class ReleaseInfo {
  const ReleaseInfo({required this.version, required this.notes, required this.page, required this.assets});
  final String version; // "1.6.2"
  final String notes;
  final Uri page;
  final List<ReleaseAsset> assets;

  ReleaseAsset? asset(String name) => assets.where((a) => a.name == name).firstOrNull;
}

/// "v1.6.10" > "1.6.9"? Partes não numéricas (sufixos) são ignoradas.
bool isNewerVersion(String latest, String current) {
  List<int> parts(String v) => v
      .replaceFirst(RegExp(r'^[vV]'), '')
      .split(RegExp(r'[+-]'))
      .first
      .split('.')
      .map((p) => int.tryParse(p) ?? 0)
      .toList();
  final a = parts(latest), b = parts(current);
  for (var i = 0; i < a.length || i < b.length; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// As notas da release no idioma [language]. O arquivo traz o português e, depois do título "English", o inglês; a
/// lista de mudanças que o GitHub acrescenta no fim fica de fora.
String releaseNotes(String body, String language) {
  final text = body
      .replaceAll('\r\n', '\n')
      .split(RegExp(r"^(#+ *What's Changed|\*\*Full Changelog\*\*)", multiLine: true))
      .first;
  final parts = text.split(RegExp(r'^#+ *English *$', multiLine: true));
  final own = language == 'pt' || parts.length < 2 ? parts.first : parts[1];
  return own.trim().replaceFirst(RegExp(r'\n-{3,}$'), '').trim(); // o traço que separa os dois idiomas
}

/// APK certo para este aparelho (os nomes vêm do workflow de release).
String apkAssetName([Abi? abi]) => switch (abi ?? Abi.current()) {
  Abi.androidArm64 => 'NexaFiles-arm64.apk',
  Abi.androidArm => 'NexaFiles-arm32.apk',
  Abi.androidX64 => 'NexaFiles-x86_64.apk',
  _ => 'NexaFiles-universal.apk',
};

ReleaseInfo parseRelease(Map<String, dynamic> j) => ReleaseInfo(
  version: (j['tag_name'] as String? ?? '').replaceFirst(RegExp(r'^[vV]'), ''),
  notes: j['body'] as String? ?? '',
  page: Uri.parse(j['html_url'] as String? ?? 'https://github.com/$updateRepo/releases'),
  assets: [
    for (final a in (j['assets'] as List? ?? const []).cast<Map<String, dynamic>>())
      if (a['browser_download_url'] is String)
        ReleaseAsset(
          a['name'] as String? ?? '',
          Uri.parse(a['browser_download_url'] as String),
          (a['size'] as num? ?? 0).toInt(),
        ),
  ],
);

/// Soma da linha "`<sha256>  <arquivo>`" do SHA256SUMS.txt para [name].
String? checksumFor(String sums, String name) {
  for (final line in const LineSplitter().convert(sums)) {
    final m = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+)$').firstMatch(line.trim());
    if (m != null && m.group(2)!.trim() == name) return m.group(1)!.toLowerCase();
  }
  return null;
}

Future<HttpClientResponse> _get(HttpClient client, Uri url, {({int start, int length})? part}) async {
  final req = await client.getUrl(url);
  req.headers.set(HttpHeaders.userAgentHeader, 'NexaFiles-updater');
  req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
  if (part != null) req.headers.set(HttpHeaders.rangeHeader, 'bytes=${part.start}-${part.start + part.length - 1}');
  final res = await req.close().timeout(const Duration(seconds: 20));
  if (res.statusCode != (part == null ? 200 : 206)) {
    await res.drain<void>();
    throw HttpException(currentL10n.coreGithubResponded('${res.statusCode}'), uri: url);
  }
  return res;
}

/// Última release publicada, ou null se não há versão mais nova que [current].
///
/// Pergunta à página do GitHub, e não à API: a API aceita 60 consultas por hora de cada internet, somando todos que
/// saem por ela, e a da operadora de celular é dividida por muita gente. A API fica de reserva.
Future<ReleaseInfo?> fetchNewerRelease(
  String current, {
  Uri Function(Uri url)? reroute, // testes
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  Uri at(Uri url) => reroute?.call(url) ?? url;
  try {
    try {
      return await _fromSite(client, current, at);
    } on Object {
      final res = await _get(client, at(Uri.https('api.github.com', '/repos/$updateRepo/releases/latest')));
      final info = parseRelease(jsonDecode(await utf8.decoder.bind(res).join()) as Map<String, dynamic>);
      return isNewerVersion(info.version, current) ? info : null;
    }
  } finally {
    client.close();
  }
}

/// "releases/latest" manda para a página da última versão: a tag está no endereço. Os arquivos saem do SHA256SUMS.txt
/// e as notas, do repositório.
Future<ReleaseInfo?> _fromSite(HttpClient client, String current, Uri Function(Uri url) at) async {
  final req = await client.getUrl(at(Uri.https('github.com', '/$updateRepo/releases/latest')));
  req
    ..followRedirects = false
    ..headers.set(HttpHeaders.userAgentHeader, 'NexaFiles-updater');
  final res = await req.close().timeout(const Duration(seconds: 20));
  await res.drain<void>();
  final tag = RegExp(r'/releases/tag/(v\d+(?:\.\d+)+)$')
      .firstMatch(res.headers.value(HttpHeaders.locationHeader) ?? '')
      ?.group(1);
  if (tag == null) throw HttpException(currentL10n.coreGithubResponded('${res.statusCode}'));
  final version = tag.substring(1);
  if (!isNewerVersion(version, current)) return null;
  Uri file(String name) => Uri.https('github.com', '/$updateRepo/releases/download/$tag/$name');
  Future<String> text(Uri url) async => utf8.decoder.bind(await _get(client, at(url))).join();
  const sums = 'SHA256SUMS.txt';
  final names = [
    for (final line in const LineSplitter().convert(await text(file(sums))))
      if (RegExp(r'^[0-9a-fA-F]{64}\s+\*?(.+)$').firstMatch(line.trim())?.group(1) case final name?) name.trim(),
  ];
  return ReleaseInfo(
    version: version,
    // Sem as notas a atualização continua valendo.
    notes: await text(Uri.https('raw.githubusercontent.com', '/$updateRepo/$tag/notas/$tag.md')).catchError((_) => ''),
    page: Uri.https('github.com', '/$updateRepo/releases/tag/$tag'),
    assets: [
      for (final name in [...names, sums]) ReleaseAsset(name, file(name), 0),
    ],
  );
}

/// Estado guardado entre aberturas: última consulta e versão que a pessoa mandou ignorar.
class UpdatePrefs {
  UpdatePrefs(this._path);
  final String _path;

  Future<Map<String, dynamic>> _read() async => (await readJsonOrNull(_path) as Map?)?.cast<String, dynamic>() ?? {};

  Future<bool> due({DateTime? now}) async {
    final last = DateTime.tryParse((await _read())['lastCheck'] as String? ?? '');
    return last == null || (now ?? DateTime.now()).difference(last) >= _checkEvery;
  }

  Future<String?> skipped() async => (await _read())['skipped'] as String?;

  Future<void> markChecked({String? skip}) async {
    final j = await _read();
    j['lastCheck'] = DateTime.now().toIso8601String();
    if (skip != null) j['skipped'] = skip;
    await writeJsonAtomic(_path, j);
  }
}

/// Baixa [asset] para [dir] e confere o SHA-256 contra o SHA256SUMS.txt da release.
/// Lança se o arquivo não bater (download corrompido ou adulterado) e apaga o que baixou.
Future<File> downloadVerified(
  ReleaseInfo release,
  ReleaseAsset asset,
  String dir, {
  void Function(int received, int total)? onProgress,
  bool Function()? cancelled,
}) async {
  final sumsAsset = release.asset('SHA256SUMS.txt');
  if (sumsAsset == null) throw FileSystemException(currentL10n.coreUpdateNoSums);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  final target = File(joinPath(dir, asset.name));
  try {
    final expected = checksumFor(await utf8.decoder.bind(await _get(client, sumsAsset.url)).join(), asset.name);
    if (expected == null) throw FileSystemException(currentL10n.coreUpdateNoSumFor(asset.name));
    await Directory(dir).create(recursive: true);
    return await downloadChecked(
      asset.url,
      expected,
      target,
      size: asset.size,
      onProgress: onProgress,
      cancelled: cancelled,
    );
  } finally {
    client.close();
  }
}

/// Baixa [url] em [target] e confere o SHA-256. Se não bater ou for cancelado, apaga e lança.
/// [zipped]: só este pedaço de um zip, descompactado (o hash é do arquivo já aberto).
Future<File> downloadChecked(
  Uri url,
  String expected,
  File target, {
  int size = 0,
  ({int start, int length})? zipped,
  void Function(int received, int total)? onProgress,
  bool Function()? cancelled,
}) async {
  // Já baixado e conferido (ex.: a pessoa foi liberar "instalar apps desconhecidos" e voltou).
  if (await target.exists() && (await sha256.bind(target.openRead()).first).toString() == expected) return target;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final res = await _get(client, url, part: zipped);
    final total = res.contentLength > 0 ? res.contentLength : size;
    final out = target.openWrite();
    final digest = _DigestSink();
    final hasher = sha256.startChunkedConversion(digest);
    var received = 0;
    try {
      final body = res.map<List<int>>((chunk) {
        if (cancelled?.call() ?? false) throw FileSystemException(currentL10n.coreDownloadCancelled);
        received += chunk.length;
        if (size > 0 && received > size) throw FileSystemException(currentL10n.coreUpdateSumMismatch);
        onProgress?.call(received, total);
        return chunk;
      });
      await for (final chunk in zipped == null ? body : body.transform(ZLibDecoder(raw: true))) {
        out.add(chunk);
        hasher.add(chunk);
      }
    } finally {
      await out.close();
    }
    hasher.close();
    if (digest.value.toString() != expected) {
      throw FileSystemException(currentL10n.coreUpdateSumMismatch);
    }
    return target;
  } on Object {
    if (await target.exists()) await target.delete().catchError((_) => target);
    rethrow;
  } finally {
    client.close();
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
