import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:xml/xml.dart';

import 'net_util.dart';

import '../l10n/l10n.dart';

// Transmitir para TV por DLNA/UPnP (Samsung, LG, Sony, Philips, TVs com Kodi/VLC…):
// SSDP acha os "renderizadores", SOAP manda abrir o endereço do arquivo e controla a reprodução.

const _ssdpAddr = '239.255.255.250';
const _ssdpPort = 1900;
const _avTransport = 'urn:schemas-upnp-org:service:AVTransport:1';

class DlnaRenderer {
  const DlnaRenderer({required this.name, required this.controlUrl, required this.host});
  final String name;
  final Uri controlUrl; // AVTransport
  final String host;

  @override
  bool operator ==(Object other) => other is DlnaRenderer && other.controlUrl == controlUrl;

  @override
  int get hashCode => controlUrl.hashCode;
}

/// Extrai nome e URL de controle do AVTransport da descrição do aparelho (XML do LOCATION).
DlnaRenderer? parseDeviceDescription(String xml, Uri location) {
  final doc = XmlDocument.parse(xml);
  String? text(XmlElement e, String name) => e.findAllElements(name).firstOrNull?.innerText.trim();
  final base = text(doc.rootElement, 'URLBase');
  final baseUri = base == null || base.isEmpty ? location : Uri.parse(base);
  for (final s in doc.findAllElements('service')) {
    final type = text(s, 'serviceType') ?? '';
    if (!type.startsWith('urn:schemas-upnp-org:service:AVTransport:')) continue;
    final control = text(s, 'controlURL');
    if (control == null) continue;
    final name = text(doc.rootElement, 'friendlyName') ?? location.host;
    final url = baseUri.resolve(control);
    // O controle tem de ficar no próprio aparelho: a descrição não pode mandar o app postar em outro host.
    if (!url.isScheme('http') || url.host != location.host) return null;
    return DlnaRenderer(name: name, controlUrl: url, host: location.host);
  }
  return null;
}

/// Procura TVs e caixas de som DLNA na rede por [timeout].
Future<List<DlnaRenderer>> discoverRenderers({Duration timeout = const Duration(seconds: 3)}) async {
  final sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  final locations = <Uri>{};
  sock.listen((e) {
    if (e != RawSocketEvent.read) return;
    final d = sock.receive();
    if (d == null) return;
    final m = RegExp(
      r'^location:\s*(\S+)',
      caseSensitive: false,
      multiLine: true,
    ).firstMatch(utf8.decode(d.data, allowMalformed: true));
    final loc = m == null ? null : Uri.tryParse(m.group(1)!);
    // Só aparelhos da rede local: um LOCATION apontando para fora faria o app buscar qualquer URL.
    if (loc != null && loc.isScheme('http') && isPrivateIPv4(loc.host)) locations.add(loc);
  });
  final search = utf8.encode(
    'M-SEARCH * HTTP/1.1\r\nHOST: $_ssdpAddr:$_ssdpPort\r\nMAN: "ssdp:discover"\r\nMX: 2\r\nST: $_avTransport\r\n\r\n',
  );
  try {
    for (var i = 0; i < 3; i++) {
      sock.send(search, InternetAddress(_ssdpAddr), _ssdpPort);
      await Future<void>.delayed(timeout ~/ 3);
    }
  } finally {
    sock.close();
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  final found = <DlnaRenderer>{};
  try {
    await Future.wait([
      for (final loc in locations)
        () async {
          try {
            final req = await client.getUrl(loc);
            req.followRedirects = false; // redirecionamento levaria para fora da rede local
            final res = await req.close().timeout(const Duration(seconds: 4));
            if (res.statusCode != 200) return;
            final r = parseDeviceDescription(await _readCapped(res).timeout(const Duration(seconds: 4)), loc);
            if (r != null) found.add(r);
          } on Object {
            // aparelho que não responde ou descrição inválida
          }
        }(),
    ]);
  } finally {
    client.close(force: true);
  }
  return found.toList()..sort((a, b) => a.name.compareTo(b.name));
}

/// Corpo como texto, abortando acima de [max] bytes (descrição de aparelho é pequena; chunked não traz tamanho).
Future<String> _readCapped(Stream<List<int>> body, {int max = 512 * 1024}) async {
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in body) {
    bytes.add(chunk);
    if (bytes.length > max) throw HttpException(currentL10n.networkResponseTooLarge);
  }
  return utf8.decode(bytes.takeBytes(), allowMalformed: true);
}

String _esc(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

/// Metadados DIDL-Lite: várias TVs só aceitam o endereço com eles (título e tipo do arquivo).
String didlFor(String url, String title, String mime) {
  final cls = mime.startsWith('video')
      ? 'object.item.videoItem'
      : mime.startsWith('audio')
      ? 'object.item.audioItem.musicTrack'
      : 'object.item.imageItem.photo';
  final didl =
      '<DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" xmlns:dc="http://purl.org/dc/elements/1.1/" '
      'xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/"><item id="0" parentID="-1" restricted="1">'
      '<dc:title>${_esc(title)}</dc:title><upnp:class>$cls</upnp:class>'
      '<res protocolInfo="http-get:*:$mime:*">${_esc(url)}</res></item></DIDL-Lite>';
  return _esc(didl); // vai dentro de outro XML (o envelope SOAP)
}

String soapEnvelope(String action, Map<String, String> args) =>
    '<?xml version="1.0" encoding="utf-8"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" '
    's:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/"><s:Body><u:$action xmlns:u="$_avTransport">'
    '${args.entries.map((e) => '<${e.key}>${e.value}</${e.key}>').join()}</u:$action></s:Body></s:Envelope>';

String formatHms(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}

Duration? parseHms(String? s) {
  final m = RegExp(r'^(\d+):(\d{2}):(\d{2})').firstMatch(s ?? '');
  if (m == null) return null;
  return Duration(hours: int.parse(m.group(1)!), minutes: int.parse(m.group(2)!), seconds: int.parse(m.group(3)!));
}

/// Controle de uma TV. Todas as ações lançam [HttpException] se a TV recusar.
class DlnaControl {
  DlnaControl(this.renderer);
  final DlnaRenderer renderer;
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 5);

  Future<String> _call(String action, [Map<String, String> args = const {}]) async {
    final req = await _client.postUrl(renderer.controlUrl);
    req.followRedirects = false;
    req.headers
      ..set('content-type', 'text/xml; charset="utf-8"')
      ..set('soapaction', '"$_avTransport#$action"');
    req.add(utf8.encode(soapEnvelope(action, {'InstanceID': '0', ...args})));
    final res = await req.close().timeout(const Duration(seconds: 8));
    final body = await _readCapped(res);
    if (res.statusCode != 200) {
      final code = RegExp(r'<errorDescription>([^<]+)').firstMatch(body)?.group(1) ?? 'erro ${res.statusCode}';
      throw HttpException(currentL10n.networkTvRefused('$action: $code'));
    }
    return body;
  }

  Future<void> load(String url, String title, String mime) async {
    await _call('Stop').catchError((_) => ''); // algumas TVs exigem parar antes de trocar
    await _call('SetAVTransportURI', {'CurrentURI': _esc(url), 'CurrentURIMetaData': didlFor(url, title, mime)});
    await play();
  }

  Future<void> play() => _call('Play', {'Speed': '1'});
  Future<void> pause() => _call('Pause');
  Future<void> stop() => _call('Stop');
  Future<void> seek(Duration to) => _call('Seek', {'Unit': 'REL_TIME', 'Target': formatHms(to)});

  /// (posição, duração) atuais; null se a TV não informar.
  Future<(Duration, Duration)?> position() async {
    final xml = await _call('GetPositionInfo');
    final pos = parseHms(RegExp(r'<RelTime>([^<]*)').firstMatch(xml)?.group(1));
    final dur = parseHms(RegExp(r'<TrackDuration>([^<]*)').firstMatch(xml)?.group(1));
    return pos == null || dur == null ? null : (pos, dur);
  }

  /// "PLAYING", "PAUSED_PLAYBACK", "STOPPED"…
  Future<String> state() async =>
      RegExp(r'<CurrentTransportState>([^<]*)').firstMatch(await _call('GetTransportInfo'))?.group(1) ?? '';

  void close() => _client.close(force: true);
}
