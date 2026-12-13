import 'package:mime/mime.dart';

import 'downloader.dart';
import '../l10n/l10n.dart';

/// Nome do .txt para um texto compartilhado: o assunto (EXTRA_SUBJECT) ou as primeiras palavras.
String textFileName(String text, {String? subject, DateTime? now}) {
  String clean(String s) => s
      .replaceAll(RegExp(r'https?://\S+'), ' ')
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  var base = clean(subject ?? '');
  if (base.isEmpty) {
    final words = clean(text).split(' ').where((w) => w.isNotEmpty).take(6).join(' ');
    base = words;
  }
  if (base.length > 60) base = base.substring(0, 60).trim();
  base = base.replaceAll(RegExp(r'[. ]+$'), ''); // Windows não aceita nome terminado em ponto/espaço
  if (base.isEmpty) {
    final d = now ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    base = currentL10n.coreSharedTextName('${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}${two(d.minute)}');
  }
  return '$base.txt';
}

/// Primeiro link http(s) do texto (apps costumam mandar "Título https://..."), ou null.
Uri? sharedUrl(String text) {
  final m = RegExp(r'https?://\S+', caseSensitive: false).firstMatch(text);
  return m == null ? null : DownloadTask.parse(m.group(0)!);
}

/// MIME pelo nome do arquivo ('application/octet-stream' se desconhecido).
String mimeOfPath(String path) => lookupMimeType(path) ?? 'application/octet-stream';

/// O arquivo [path] atende algum dos filtros do app que pediu ("image/*", "application/pdf", "*/*")?
bool mimeAccepted(String path, List<String> patterns) {
  if (patterns.isEmpty) return true;
  final mime = mimeOfPath(path).toLowerCase();
  final major = mime.split('/').first;
  for (final raw in patterns) {
    final p = raw.trim().toLowerCase();
    if (p.isEmpty || p == '*/*' || p == '*' || p == mime) return true;
    if (p.endsWith('/*') && p.substring(0, p.length - 2) == major) return true;
  }
  return false;
}
