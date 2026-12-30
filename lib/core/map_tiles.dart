import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:package_info_plus/package_info_plus.dart';

import 'fs.dart';
import 'platform_bridge.dart' show appTempDir;

/// Os quadros do mapa, do OpenStreetMap. As regras de uso (operations.osmfoundation.org/policies/tiles) pedem: dizer
/// quem é o app, mostrar o crédito, guardar cada quadro por pelo menos 7 dias e pedir só o que está na tela.
class MapTiles {
  MapTiles({HttpClient? client, this._dir, Uri? base})
    : _client = client ?? HttpClient(),
      _base = base ?? Uri.https('tile.openstreetmap.org') {
    _client
      ..connectionTimeout = const Duration(seconds: 15)
      ..maxConnectionsPerHost = 4;
  }

  static const maxZoom = 19;
  static const _keep = Duration(days: 7), _forget = Duration(days: 45), _maxBytes = 80 * 1024 * 1024;

  final HttpClient _client;
  final Uri _base;
  Future<Directory>? _dir;
  final _queue = Queue<(int, int, int, Completer<Uint8List?>)>();
  final _asked = <(int, int, int), Future<Uint8List?>>{};
  var _active = 0, _closed = false;
  Future<String>? _agent;

  /// O último pedido falhou por falta de internet.
  bool offline = false;

  Future<Directory> _folder() => _dir ??= () async {
    final dir = await Directory(joinPath((await appTempDir()).path, 'mapa')).create(recursive: true);
    unawaited(_tidy(dir));
    return dir;
  }();

  static Future<void> _tidy(Directory dir) async {
    try {
      final files = <(File, FileStat)>[
        await for (final f in dir.list())
          if (f is File) (f, await f.stat()),
      ]..sort((a, b) => b.$2.modified.compareTo(a.$2.modified));
      var total = 0;
      for (final (f, st) in files) {
        total += st.size;
        if (total > _maxBytes || DateTime.now().difference(st.modified) > _forget) await f.delete();
      }
    } on FileSystemException {
      // a pasta de cache foi limpa no meio
    }
  }

  /// O PNG do quadro, ou null (sem internet e nunca visto). Os pedidos mais novos passam na frente: são os que estão
  /// na tela agora.
  Future<Uint8List?> tile(int z, int x, int y) => _asked[(z, x, y)] ??= () {
    final c = Completer<Uint8List?>();
    _queue.addFirst((z, x, y, c));
    _pump();
    return c.future.whenComplete(() {
      _asked.remove((z, x, y)); // sem devolver: seria este mesmo Future, esperando por ele próprio
    });
  }();

  /// O que ainda não começou e já saiu da tela não precisa mais ser pedido.
  void keepOnly(bool Function(int z, int x, int y) wanted) {
    _queue.removeWhere((q) {
      if (wanted(q.$1, q.$2, q.$3)) return false;
      q.$4.complete(null);
      return true;
    });
  }

  void _pump() {
    while (_active < 4 && _queue.isNotEmpty && !_closed) {
      final (z, x, y, done) = _queue.removeFirst();
      _active++;
      _load(z, x, y).then(done.complete, onError: (_) => done.complete(null)).whenComplete(() {
        _active--;
        _pump();
      });
    }
  }

  Future<Uint8List?> _load(int z, int x, int y) async {
    final file = File(joinPath((await _folder()).path, '${z}_${x}_$y.png'));
    final st = await file.stat(), have = st.type == FileSystemEntityType.file && st.size > 0;
    if (have && DateTime.now().difference(st.modified) < _keep) return file.readAsBytes();
    try {
      final req = await _client.getUrl(_base.replace(path: '/$z/$x/$y.png'));
      req.headers.set(HttpHeaders.userAgentHeader, await (_agent ??= _userAgent()));
      if (have) req.headers.ifModifiedSince = st.modified;
      final res = await req.close().timeout(const Duration(seconds: 20));
      offline = false;
      if (res.statusCode == HttpStatus.notModified) {
        await res.drain<void>();
        await file.setLastModified(DateTime.now());
        return await file.readAsBytes();
      }
      if (res.statusCode != HttpStatus.ok) {
        await res.drain<void>();
        return have ? await file.readAsBytes() : null;
      }
      final out = BytesBuilder(copy: false);
      await for (final part in res.timeout(const Duration(seconds: 20))) {
        out.add(part);
        if (out.length > 2 * 1024 * 1024) throw const HttpException('quadro grande demais');
      }
      final bytes = out.takeBytes();
      await writeAtomic(file.path, bytes).catchError((_) {}); // sem espaço: só não fica guardado
      return bytes;
    } on Exception {
      offline = true;
      return have ? file.readAsBytes() : null;
    }
  }

  static Future<String> _userAgent() async {
    final v = (await PackageInfo.fromPlatform()).version;
    return 'NexaFiles/$v (+https://github.com/Salientekill/nexa-files)';
  }

  void close() {
    _closed = true;
    for (final q in _queue) {
      q.$4.complete(null);
    }
    _queue.clear();
    _client.close(force: true);
  }
}
