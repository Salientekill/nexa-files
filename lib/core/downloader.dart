import 'dart:io';

import 'package:flutter/foundation.dart';

import 'fs.dart';
import 'platform_bridge.dart';
import '../l10n/l10n.dart';

enum DownloadState { running, done, failed, cancelled }

/// Download HTTP(S) com progresso. O nome vem do Content-Disposition ou do fim da URL.
class DownloadTask extends ChangeNotifier {
  DownloadTask(this.url, this.dir, {this.fileName});

  final Uri url;
  final String dir;
  final String? fileName; // escolhido pela pessoa; null = do servidor ou da URL
  String name = '';
  String? path;
  int received = 0;
  int? total;
  DownloadState state = DownloadState.running;
  String? error;
  bool _cancel = false;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  double? get progress => total != null && total! > 0 ? received / total! : null;
  void cancel() => _cancel = true;

  /// Só http/https com host — evita file://, content:// e afins digitados ou colados.
  static Uri? parse(String text) {
    final u = Uri.tryParse(text.trim());
    if (u == null || !(u.isScheme('http') || u.isScheme('https')) || u.host.isEmpty) return null;
    return u;
  }

  static String nameFrom(Uri url, String? disposition) {
    final m = RegExp(r'''filename\*?=(?:UTF-8'')?"?([^";]+)"?''', caseSensitive: false).firstMatch(disposition ?? '');
    String decode(String s) {
      try {
        return Uri.decodeComponent(s);
      } on ArgumentError {
        return s; // "%" solto no nome: usa como veio
      }
    }

    // pathSegments já vem decodificado; só o filename do cabeçalho pode vir em %XX.
    var name = m != null ? decode(m.group(1)!) : url.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => '');
    return safeName(name);
  }

  /// Nome que não sai da pasta de destino nem usa caracteres proibidos.
  static String safeName(String raw) {
    final name = baseName(raw.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')).trim();
    return name.isEmpty || name == '.' || name == '..' ? 'download' : name;
  }

  /// Mesmo link, nome e pasta, do zero.
  DownloadTask again() => DownloadTask(url, dir, fileName: fileName);

  Future<void> run() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    IOSink? out;
    try {
      final res = await (await client.getUrl(url)).close();
      if (res.statusCode >= 400) throw HttpException(currentL10n.coreServerResponded('${res.statusCode}'), uri: url);
      total = res.contentLength >= 0 ? res.contentLength : null;
      final chosen = fileName?.trim() ?? '';
      name = chosen.isNotEmpty ? safeName(chosen) : nameFrom(url, res.headers.value('content-disposition'));
      await Directory(dir).create(recursive: true);
      path = await uniquePath(dir, name);
      name = baseName(path!); // "arquivo (1).zip" quando já existe: a lista mostra o nome real
      out = File(path!).openWrite();
      var unflushed = 0;
      await for (final chunk in res) {
        if (_cancel) break;
        out.add(chunk);
        received += chunk.length;
        // Rede rápida + disco lento: sem esperar a gravação, o download inteiro iria parar na RAM.
        if ((unflushed += chunk.length) > 4 * 1024 * 1024) {
          unflushed = 0;
          await out.flush();
        }
        final now = DateTime.now();
        if (now.difference(_last).inMilliseconds > 150) {
          _last = now;
          notifyListeners();
        }
      }
      await out.close();
      if (_cancel) {
        await File(path!).delete();
        state = DownloadState.cancelled;
      } else {
        state = DownloadState.done;
        await scanMedia([path!]);
      }
    } on Object catch (e) {
      await out?.close().catchError((_) {});
      if (path != null) await File(path!).delete().catchError((_) => File(path!)); // não deixa arquivo pela metade
      error = e is HttpException ? e.message : '$e';
      state = DownloadState.failed;
    } finally {
      client.close(force: true);
      notifyListeners();
    }
  }
}

/// Downloads da sessão (a tela pode fechar e reabrir sem perder o andamento).
final downloads = ValueNotifier<List<DownloadTask>>(const []);
