import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:zxing_lib/common.dart' show GlobalHistogramBinarizer, HybridBinarizer;
import 'package:zxing_lib/multi.dart' show QRCodeMultiReader;
import 'package:zxing_lib/qrcode.dart' show QRCodeReader;
import 'package:zxing_lib/zxing.dart' as zx;

import 'photo_ai.dart' show decodePhoto;

// Lê QR Codes de uma foto ou print, no próprio aparelho, e entende o que há neles antes de abrir qualquer coisa.

/// Um código achado: o texto e os 4 cantos, de 0 a 1 na foto.
typedef QrFound = ({String text, List<ui.Offset> corners});

/// Do tamanho mais provável ao menos: um print lê melhor inteiro, uma foto de longe, ampliada.
const _sides = [1280, 720, 2560];

Future<List<QrFound>> readQrCodes(String path) async {
  for (final side in _sides) {
    final image = await decodePhoto(path, side);
    final w = image.width, h = image.height;
    final rgba = (await image.toByteData())!.buffer.asUint8List();
    image.dispose();
    final found = await Isolate.run(_scan(TransferableTypedData.fromList([rgba]), w, h));
    if (found.isNotEmpty) return found;
  }
  return const [];
}

List<QrFound> Function() _scan(TransferableTypedData data, int w, int h) =>
    () => scanQr(data.materialize().asUint8List(), w, h);

List<QrFound> scanQr(Uint8List rgba, int w, int h) {
  final light = Uint8List(w * h);
  for (var i = 0, p = 0; i < light.length; i++, p += 4) {
    final gap = 255 - rgba[p + 3]; // transparente é branco
    light[i] = (rgba[p] + 2 * rgba[p + 1] + rgba[p + 2]) ~/ 4 + gap;
  }
  final hints = zx.DecodeHint(tryHarder: true);
  final source = zx.RGBLuminanceSource.orig(w, h, light);
  for (final s in <zx.LuminanceSource>[source, zx.InvertedLuminanceSource(source)]) {
    for (final b in [HybridBinarizer(s), GlobalHistogramBinarizer(s)]) {
      final bitmap = zx.BinaryBitmap(b), results = <zx.Result>[];
      try {
        results.addAll(QRCodeMultiReader().decodeMultiple(bitmap, hints));
      } on Object {
        // nenhum: tenta o leitor comum, que insiste mais
      }
      if (results.isEmpty) {
        try {
          results.add(QRCodeReader().decode(bitmap, hints));
        } on Object {
          continue;
        }
      }
      final seen = <String>{};
      return [
        for (final r in results)
          if (r.text.isNotEmpty && seen.add(r.text)) (text: r.text, corners: _corners(r.resultPoints, w, h)),
      ];
    }
  }
  return const [];
}

/// Os três quadrados grandes do código dão o meio deles; os cantos ficam um pouco para fora.
List<ui.Offset> _corners(List<zx.ResultPoint?>? points, int w, int h) {
  if (points == null || points.length < 3 || points.take(3).any((p) => p == null)) return const [];
  ui.Offset at(int i) => ui.Offset(points[i]!.x, points[i]!.y);
  final down = at(0), corner = at(1), right = at(2), last = down + right - corner;
  final center = (down + right) / 2;
  return [
    for (final p in [corner, right, last, down])
      () {
        final o = center + (p - center) * 1.34;
        return ui.Offset((o.dx / w).clamp(0, 1), (o.dy / h).clamp(0, 1));
      }(),
  ];
}

// ---- O que está escrito ----

sealed class QrContent {
  const QrContent(this.raw);
  final String raw;
}

class QrText extends QrContent {
  const QrText(super.raw);
}

/// Endereço da internet, telefone, e-mail ou mensagem. [title]: o que mostrar grande (o site, o número).
class QrLink extends QrContent {
  const QrLink(super.raw, this.kind, this.title);
  final QrLinkKind kind;
  final String title;

  /// Site sem conexão segura, ou com letras de outro alfabeto que imitam as nossas.
  bool get suspicious =>
      kind == QrLinkKind.web &&
      (raw.toLowerCase().startsWith('http:') || title.contains('xn--') || title.codeUnits.any((c) => c > 0x24F));
}

enum QrLinkKind { web, phone, mail, sms, place }

class QrWifi extends QrContent {
  const QrWifi(super.raw, {required this.name, required this.password, required this.type, required this.hidden});
  final String name, password;
  final String type; // WPA, SAE, WEP ou nopass
  final bool hidden;

  bool get open => password.isEmpty;
}

class QrContact extends QrContent {
  const QrContact(super.raw, {required this.name, required this.phones, required this.mails, required this.company});
  final String name, company;
  final List<String> phones, mails;
}

class QrPix extends QrContent {
  const QrPix(super.raw, {required this.name, required this.city, this.amount, required this.valid});
  final String name, city;
  final double? amount; // null: quem paga escolhe
  final bool valid; // a soma de verificação confere
}

QrContent parseQr(String text) {
  final raw = text.trim(), up = raw.toUpperCase();
  if (up.startsWith('WIFI:')) return _wifi(raw) ?? QrText(raw);
  if (up.startsWith('BEGIN:VCARD')) return _vcard(raw);
  if (up.startsWith('MECARD:')) return _mecard(raw);
  if (raw.startsWith('000201') && up.contains('BR.GOV.BCB.PIX')) return _pix(raw) ?? QrText(raw);
  final uri = Uri.tryParse(raw);
  if (uri != null && !raw.contains(RegExp(r'\s'))) {
    switch (uri.scheme.toLowerCase()) {
      case 'http' || 'https' when uri.host.isNotEmpty:
        return QrLink(raw, QrLinkKind.web, uri.host.replaceFirst(RegExp(r'^www\.'), ''));
      case 'tel':
        return QrLink(raw, QrLinkKind.phone, Uri.decodeComponent(uri.path));
      case 'mailto':
        return QrLink(raw, QrLinkKind.mail, Uri.decodeComponent(uri.path));
      case 'smsto' || 'sms':
        return QrLink('sms:${raw.substring(raw.indexOf(':') + 1)}', QrLinkKind.sms, uri.path.split(':').first);
      case 'geo':
        return QrLink(raw, QrLinkKind.place, uri.path.split(';').first);
    }
    // "www.site.com.br" sem o começo.
    if (RegExp(r'^www\.[^/\s]+\.[a-z]{2,}(/\S*)?$', caseSensitive: false).hasMatch(raw)) {
      return QrLink('https://$raw', QrLinkKind.web, raw.substring(4).split('/').first);
    }
  }
  return QrText(raw);
}

/// "S:nome;T:WPA;P:senha;;": as partes, com a barra invertida protegendo ; : , e ela mesma.
Map<String, String> _fields(String body) {
  final out = <String, String>{}, part = StringBuffer();
  String? key;
  for (var i = 0; i < body.length; i++) {
    final c = body[i];
    if (c == r'\' && i + 1 < body.length) {
      part.write(body[++i]);
    } else if (c == ':' && key == null) {
      key = part.toString().toUpperCase();
      part.clear();
    } else if (c == ';') {
      if (key != null) out.putIfAbsent(key, part.toString);
      key = null;
      part.clear();
    } else {
      part.write(c);
    }
  }
  if (key != null) out.putIfAbsent(key, part.toString);
  return out;
}

QrWifi? _wifi(String raw) {
  final f = _fields(raw.substring(5)), name = f['S'] ?? '';
  if (name.isEmpty) return null;
  final type = (f['T'] ?? '').toUpperCase();
  return QrWifi(
    raw,
    name: name,
    password: type == 'NOPASS' ? '' : f['P'] ?? '',
    type: type.isEmpty ? 'nopass' : type,
    hidden: f['H']?.toLowerCase() == 'true',
  );
}

QrContact _mecard(String raw) {
  final f = _fields(raw.substring(7));
  return QrContact(
    raw,
    name: (f['N'] ?? '').split(',').reversed.map((s) => s.trim()).where((s) => s.isNotEmpty).join(' '),
    phones: [?f['TEL']],
    mails: [?f['EMAIL']],
    company: f['ORG'] ?? '',
  );
}

QrContact _vcard(String raw) {
  var name = '', full = '', company = '';
  final phones = <String>[], mails = <String>[];
  // Linha que começa com espaço continua a de cima.
  for (final line in raw.replaceAll(RegExp(r'\r?\n[ \t]'), '').split(RegExp(r'\r?\n'))) {
    final colon = line.indexOf(':');
    if (colon < 0) continue;
    final head = line.substring(0, colon).toUpperCase().split(';'), key = head.first.split('.').last;
    var value = line.substring(colon + 1);
    if (head.any((h) => h.contains('QUOTED-PRINTABLE'))) value = _quoted(value);
    String plain(String s) => s.replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1] == 'n' ? ' ' : m[1]!).trim();
    switch (key) {
      case 'FN':
        full = plain(value);
      case 'N':
        final p = value.split(RegExp(r'(?<!\\);')).map(plain).toList();
        name = [if (p.length > 1) p[1], p.first].where((s) => s.isNotEmpty).join(' ');
      case 'ORG':
        company = plain(value.replaceAll(RegExp(r'(?<!\\);'), ' ')).trim();
      case 'TEL':
        phones.add(plain(value).replaceFirst(RegExp('^tel:', caseSensitive: false), ''));
      case 'EMAIL':
        mails.add(plain(value));
    }
  }
  return QrContact(raw, name: full.isNotEmpty ? full : name, phones: phones, mails: mails, company: company);
}

String _quoted(String s) {
  final bytes = <int>[];
  for (var i = 0; i < s.length; i++) {
    final code = s[i] == '=' && i + 2 < s.length ? int.tryParse(s.substring(i + 1, i + 3), radix: 16) : null;
    if (code == null) {
      bytes.addAll(utf8.encode(s[i]));
    } else {
      bytes.add(code);
      i += 2;
    }
  }
  return utf8.decode(bytes, allowMalformed: true);
}

/// Os campos do Pix: dois números que dizem o que é, dois com o tamanho e o valor.
Map<String, String>? _tlv(String s) {
  final out = <String, String>{};
  for (var i = 0; i < s.length;) {
    if (i + 4 > s.length) return null;
    final n = int.tryParse(s.substring(i + 2, i + 4));
    if (n == null || i + 4 + n > s.length) return null;
    out[s.substring(i, i + 2)] = s.substring(i + 4, i + 4 + n);
    i += 4 + n;
  }
  return out;
}

QrPix? _pix(String raw) {
  final f = _tlv(raw);
  if (f == null) return null;
  final sum = f['63'], amount = double.tryParse(f['54'] ?? '');
  return QrPix(
    raw,
    name: f['59']?.trim() ?? '',
    city: f['60']?.trim() ?? '',
    amount: amount != null && amount > 0 ? amount : null,
    valid:
        sum != null &&
        raw.length > 4 &&
        crc16(raw.substring(0, raw.length - 4)).toRadixString(16).padLeft(4, '0') == sum.toLowerCase(),
  );
}

/// CRC-16/CCITT, a soma de verificação do Pix.
int crc16(String s) {
  var c = 0xFFFF;
  for (final b in utf8.encode(s)) {
    c ^= b << 8;
    for (var k = 0; k < 8; k++) {
      c = c & 0x8000 != 0 ? (c << 1 ^ 0x1021) & 0xFFFF : c << 1 & 0xFFFF;
    }
  }
  return c;
}
