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
/// [onFound] recebe a lista a cada uma achada: quem responde rápido não espera as lentas.
Future<List<DlnaRenderer>> discoverRenderers({
  Duration timeout = const Duration(seconds: 8),
  void Function(List<DlnaRenderer>)? onFound,
}) async {
  final sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  final locations = <Uri>{}, found = <DlnaRenderer>{}, reading = <Future<void>>[];
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  List<DlnaRenderer> sorted() => found.toList()..sort((a, b) => a.name.compareTo(b.name));

  Future<void> read(Uri loc) async {
    // Algumas acordam ao ouvir a busca e recusam o primeiro pedido.
    for (var i = 0; i < 2; i++) {
      try {
        final req = await client.getUrl(loc);
        // Redirecionamento levaria para fora da rede local.
        req
          ..followRedirects = false
          ..persistentConnection = false;
        final res = await req.close().timeout(const Duration(seconds: 6));
        if (res.statusCode != 200) return;
        final r = parseDeviceDescription(await _readCapped(res).timeout(const Duration(seconds: 6)), loc);
        if (r != null && found.add(r)) onFound?.call(sorted());
        return;
      } on XmlException {
        return; // não é uma descrição de aparelho
      } on Object {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
  }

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
    if (loc != null && loc.isScheme('http') && isPrivateIPv4(loc.host) && locations.add(loc)) {
      reading.add(read(loc));
    }
  });
  List<int> search(String target) => utf8.encode(
    'M-SEARCH * HTTP/1.1\r\nHOST: $_ssdpAddr:$_ssdpPort\r\nMAN: "ssdp:discover"\r\nMX: 2\r\nST: $target\r\n\r\n',
  );
  try {
    for (var i = 0; i < 4; i++) {
      // Umas respondem só pelo serviço, outras só pelo tipo de aparelho.
      for (final target in const [_avTransport, 'urn:schemas-upnp-org:device:MediaRenderer:1']) {
        sock.send(search(target), InternetAddress(_ssdpAddr), _ssdpPort);
      }
      await Future<void>.delayed(timeout ~/ 4);
    }
    await Future.wait([...reading]);
  } finally {
    sock.close();
    client.close(force: true);
  }
  return sorted();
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
/// [subtitle]: endereço da legenda .srt. Não há um jeito só: cada marca procura num lugar, então vai em todos.
String didlFor(String url, String title, String mime, {String? subtitle}) {
  final cls = mime.startsWith('video')
      ? 'object.item.videoItem'
      : mime.startsWith('audio')
      ? 'object.item.audioItem.musicTrack'
      : 'object.item.imageItem.photo';
  final sub = subtitle == null ? null : _esc(subtitle);
  // LG e Philips leem o atributo; Samsung, as marcas "sec"; Sony, Kodi e outras, o segundo "res".
  final spaces = sub == null ? '' : ' xmlns:sec="http://www.sec.co.kr/" xmlns:pv="http://www.pv.com/pvns/"';
  final inside = sub == null ? '' : ' pv:subtitleFileType="srt" pv:subtitleFileUri="$sub"';
  final beside = sub == null
      ? ''
      : '<res protocolInfo="http-get:*:text/srt:*">$sub</res>'
            '<sec:CaptionInfoEx sec:type="srt">$sub</sec:CaptionInfoEx><sec:CaptionInfo sec:type="srt">$sub</sec:CaptionInfo>';
  final didl =
      '<DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" xmlns:dc="http://purl.org/dc/elements/1.1/" '
      'xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/"$spaces><item id="0" parentID="-1" restricted="1">'
      '<dc:title>${_esc(title)}</dc:title><upnp:class>$cls</upnp:class>'
      '<res protocolInfo="http-get:*:$mime:*"$inside>${_esc(url)}</res>$beside</item></DIDL-Lite>';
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

/// A TV respondeu que não.
class TvRefused extends HttpException {
  const TvRefused(super.message);
}

/// Controle de uma TV. Todas as ações lançam [HttpException] se a TV recusar.
class DlnaControl {
  DlnaControl(this.renderer);
  final DlnaRenderer renderer;
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  bool _closed = false;
  static const _ask = Duration(seconds: 6); // consulta de rotina: se falhar, a próxima vem logo

  /// Uma TV acordando ou carregando o vídeo demora e às vezes derruba a conexão: tenta de novo antes de desistir.
  /// [patient]: a TV só responde depois de abrir o arquivo.
  Future<String> _call(String action, [Map<String, String> args = const {}, bool patient = false]) async {
    for (var i = 1; ; i++) {
      try {
        return await _once(action, args, Duration(seconds: patient ? 25 : 10));
      } on TvRefused {
        rethrow;
      } on Exception {
        if (_closed || i == 3) rethrow;
        await Future<void>.delayed(Duration(seconds: i));
      }
    }
  }

  Future<String> _once(String action, Map<String, String> args, Duration wait) async {
    final req = await _client.postUrl(renderer.controlUrl);
    req
      ..followRedirects = false
      ..persistentConnection = false; // muitas TVs fecham a conexão parada, e o próximo comando se perderia
    req.headers
      ..set('content-type', 'text/xml; charset="utf-8"')
      ..set('soapaction', '"$_avTransport#$action"');
    req.add(utf8.encode(soapEnvelope(action, {'InstanceID': '0', ...args})));
    final res = await req.close().timeout(wait);
    final body = await _readCapped(res).timeout(wait);
    if (res.statusCode != 200) {
      final code = RegExp(r'<errorDescription>([^<]+)').firstMatch(body)?.group(1) ?? 'erro ${res.statusCode}';
      throw TvRefused(currentL10n.networkTvRefused('$action: $code'));
    }
    return body;
  }

  Future<void> load(String url, String title, String mime, {String? subtitle}) async {
    // Algumas TVs exigem parar antes de trocar. Uma tentativa basta: a de verdade é a seguinte.
    await _once('Stop', const {}, const Duration(seconds: 10)).catchError((_) => '');
    Future<void> open(String? sub) => _call('SetAVTransportURI', {
      'CurrentURI': _esc(url),
      'CurrentURIMetaData': didlFor(url, title, mime, subtitle: sub),
    }, true);
    try {
      await open(subtitle);
    } on TvRefused {
      if (subtitle == null) rethrow;
      await open(null); // modelo que não entende a legenda: melhor o vídeo sem ela do que nada
    }
    // Enquanto abre o arquivo, a TV responde que ainda não pode tocar.
    for (var i = 1; ; i++) {
      try {
        return await play();
      } on TvRefused {
        if (_closed || i == 5) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 1500));
      }
    }
  }

  Future<void> play() => _call('Play', {'Speed': '1'}, true);
  Future<void> pause() => _call('Pause');
  Future<void> stop() => _call('Stop');
  Future<void> seek(Duration to) => _call('Seek', {'Unit': 'REL_TIME', 'Target': formatHms(to)});

  /// (posição, duração) atuais; null se a TV não informar.
  Future<(Duration, Duration)?> position() async {
    final xml = await _once('GetPositionInfo', const {}, _ask);
    final pos = parseHms(RegExp(r'<RelTime>([^<]*)').firstMatch(xml)?.group(1));
    final dur = parseHms(RegExp(r'<TrackDuration>([^<]*)').firstMatch(xml)?.group(1));
    return pos == null || dur == null ? null : (pos, dur);
  }

  /// "PLAYING", "PAUSED_PLAYBACK", "STOPPED"…
  Future<String> state() async =>
      RegExp(r'<CurrentTransportState>([^<]*)').firstMatch(await _once('GetTransportInfo', const {}, _ask))?.group(1) ??
      '';

  void close() {
    _closed = true;
    _client.close(force: true);
  }
}
