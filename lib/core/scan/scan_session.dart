import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../fs.dart';
import '../pdf_tools.dart' show PreparedImage;
import '../platform_bridge.dart';
import 'sheet_detect.dart';
import 'sheet_render.dart';

/// Uma foto do scanner e o que a pessoa escolheu para ela.
class ScanPage {
  ScanPage(this.photo, this.found, this.filter) : quad = found ?? fullQuad;

  final String photo;

  /// Folha achada sozinha; null = nada convenceu e vale a foto inteira.
  final Quad? found;
  Quad quad;
  int turns = 0;
  ScanFilter filter;

  /// Página pronta em tamanho de tela.
  Uint8List? preview;

  int _version = 0;
  String? _output;
  int _width = 0, _height = 0;
  Future<void>? _render;
}

/// Tamanho do arquivo final.
enum ScanQuality {
  high(scanMaxSide, 90),
  medium(1700, 80),
  small(1200, 65);

  const ScanQuality(this.maxSide, this.jpeg);
  final int maxSide, jpeg;
}

typedef _Photo = ({Uint8List rgba, int width, int height});

/// Páginas de um documento sendo escaneado, em arquivos temporários do app.
class ScanSession extends ChangeNotifier {
  ScanSession._(this._dir);

  final Directory _dir;
  final pages = <ScanPage>[];

  /// Filtro das próximas páginas: o último que a pessoa escolheu.
  ScanFilter filter = ScanFilter.document;

  /// Página que a próxima foto substitui ("Refazer").
  ScanPage? retake;

  int _count = 0;
  bool _closed = false;
  Future<void> _queue = Future.value();

  // Foto reduzida da última página mexida: trocar filtro ou canto não relê o arquivo.
  (String, _Photo)? _small;

  static Future<Directory> _root() async => Directory(joinPath((await appTempDir()).path, 'scan'));

  static Future<ScanSession> open() async {
    final root = await _root();
    // Sobra de uma sessão que o sistema encerrou no meio e do último compartilhamento.
    if (await root.exists()) await root.delete(recursive: true).catchError((Object _) => root);
    return ScanSession._(
      await Directory(joinPath(root.path, '${DateTime.now().microsecondsSinceEpoch}')).create(recursive: true),
    );
  }

  /// Caminho livre para a próxima foto da câmera.
  String nextPhoto() => joinPath(_dir.path, 'foto${_count++}.jpg');

  /// Acrescenta a foto em [path] (ou troca a página de [retake]), já com a folha achada.
  Future<ScanPage> add(String path) async {
    final small = await _decode(path, _previewSource);
    final page = ScanPage(path, await _detect(small), filter);
    if (_closed) return page;
    _small = (path, small);
    final at = retake == null ? -1 : pages.indexOf(retake!);
    retake = null;
    at < 0 ? pages.add(page) : pages[at] = page;
    await update(page);
    return page;
  }

  static const _previewSource = 1400, _previewSide = 1100;

  /// Refaz a página depois de mudar canto, giro ou filtro: primeiro a prévia, depois a versão final em segundo plano.
  Future<void> update(ScanPage page) async {
    final version = ++page._version;
    page._output = null;
    final cached = _small;
    final small = cached != null && cached.$1 == page.photo ? cached.$2 : await _decode(page.photo, _previewSource);
    _small = (page.photo, small);
    final (jpeg, _, _) = await _render(small, page, _previewSide, 88);
    if (_closed || page._version != version) return;
    page.preview = jpeg;
    notifyListeners();
    // Uma de cada vez: cada foto aberta ocupa dezenas de MB.
    page._render = _queue = _queue.catchError((Object _) {}).then((_) => _finish(page, version));
    unawaited(page._render!.catchError((Object e) => debugPrint('Página do scanner: $e')));
  }

  Future<void> _finish(ScanPage page, int version) async {
    if (_closed || page._version != version) return;
    final photo = await _decode(page.photo, _photoSide);
    final (jpeg, w, h) = await _render(photo, page, scanMaxSide, ScanQuality.high.jpeg);
    if (_closed || page._version != version) return;
    final out = joinPath(_dir.path, 'pagina${_count++}.jpg');
    await File(out).writeAsBytes(jpeg);
    page
      .._output = out
      .._width = w
      .._height = h;
  }

  static const _photoSide = 3200;

  /// Miniaturas da página em cada filtro.
  Future<Map<ScanFilter, Uint8List>> filterThumbs(ScanPage page) async {
    final photo = await _decode(page.photo, 360);
    final quad = page.quad, turns = page.turns;
    return Isolate.run(() => {for (final f in ScanFilter.values) f: _renderSync(photo, quad, turns, f, 220, 80).$1});
  }

  void remove(ScanPage page) {
    page._version++;
    pages.remove(page);
    notifyListeners();
  }

  void restore(ScanPage page, int index) {
    pages.insert(min(index, pages.length), page);
    unawaited(update(page));
    notifyListeners();
  }

  void move(ScanPage page, int to) {
    pages
      ..remove(page)
      ..insert(to.clamp(0, pages.length), page);
    notifyListeners();
  }

  /// As páginas no tamanho escolhido, na ordem. [onProgress]: quantas já estão prontas.
  Future<List<PreparedImage>> export(ScanQuality quality, [void Function(int)? onProgress]) async {
    final out = <PreparedImage>[];
    for (final p in [...pages]) {
      if (p._output == null) {
        await p._render?.catchError((Object _) {});
        if (p._output == null) await _finish(p, p._version);
      }
      final path = p._output!, w = p._width, h = p._height;
      out.add(
        quality == ScanQuality.high
            ? (await File(path).readAsBytes(), w, h)
            : await Isolate.run(() => _shrinkJpeg(path, quality)),
      );
      onProgress?.call(out.length);
    }
    return out;
  }

  /// Pasta para o arquivo que vai a outro app; fica até o próximo uso do scanner.
  Future<String> shareDir() async =>
      (await Directory(joinPath((await _root()).path, 'enviar')).create(recursive: true)).path;

  void close() {
    _closed = true;
    _small = null;
    unawaited(
      _queue.catchError((Object _) {}).then((_) => _dir.delete(recursive: true)).then((_) {}, onError: (Object _) {}),
    );
  }

  static Future<_Photo> _decode(String path, int maxSide) async {
    final buffer = await ui.ImmutableBuffer.fromFilePath(path);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (w, h) {
        final k = min(1.0, maxSide / max(w, h));
        return ui.TargetImageSize(width: max(1, (w * k).round()), height: max(1, (h * k).round()));
      },
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final r = (rgba: data!.buffer.asUint8List(), width: image.width, height: image.height);
    image.dispose();
    return r;
  }

  static Future<Quad?> _detect(_Photo p) => Isolate.run(() {
    final q = detectSheet(shrinkRgba(p.rgba, p.width, p.height));
    return q == null ? null : insetQuad(q);
  });

  static Future<PreparedImage> _render(_Photo p, ScanPage page, int maxSide, int quality) {
    final quad = page.quad, turns = page.turns, filter = page.filter;
    return Isolate.run(() => _renderSync(p, quad, turns, filter, maxSide, quality));
  }
}

PreparedImage _renderSync(_Photo p, Quad quad, int turns, ScanFilter filter, int maxSide, int quality) {
  final page = flattenSheet(p.rgba, p.width, p.height, quad, turns: turns, maxSide: maxSide);
  applyFilter(page, filter);
  return (encodeJpeg(page, quality: quality), page.width, page.height);
}

PreparedImage _shrinkJpeg(String path, ScanQuality q) {
  var im = img.decodeJpg(File(path).readAsBytesSync())!;
  if (max(im.width, im.height) > q.maxSide) {
    im = im.width > im.height
        ? img.copyResize(im, width: q.maxSide, interpolation: img.Interpolation.average)
        : img.copyResize(im, height: q.maxSide, interpolation: img.Interpolation.average);
  }
  return (img.encodeJpg(im, quality: q.jpeg), im.width, im.height);
}
