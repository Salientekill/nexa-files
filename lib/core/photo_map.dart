import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import 'analysis.dart';
import 'file_kinds.dart';
import 'file_memo.dart';
import 'fs.dart';
import 'jobs.dart';
import 'photo_location.dart';
import 'storage_index.dart';

// As fotos por lugar. O lugar sai da própria foto e o nome da cidade de uma lista que vem no app; da internet vem só
// o desenho do mapa (map_tiles.dart).

typedef PlacedPhoto = ({AnalysisItem item, double lat, double lon});

const _memo = 'lugares';
const _exts = {'jpg', 'jpeg', 'heic', 'heif', 'avif', 'webp', 'dng'};

List<AnalysisItem> Function(StorageIndex) placeablePhotosQuery(String root, List<String> hidden) =>
    (idx) => [
      for (final p in idx.filesOfKind(root, FileKind.image, skipNomedia: true))
        if (_exts.contains(extensionOf(p.path)) && !hidden.any((h) => isWithin(h, p.path))) p,
    ];

/// Lê onde cada foto foi tirada; o que já foi lido fica guardado em [memoDir]. Num isolate.
Job<List<PlacedPhoto>> placesJob(List<AnalysisItem> photos, {void Function(int done)? onProgress, String? memoDir}) =>
    Job.start((report) => readPlaces(photos, memoDir, report), onProgress: onProgress);

List<PlacedPhoto> readPlaces(List<AnalysisItem> photos, String? memoDir, void Function(int) report) {
  final memo = FileMemo.open(memoDir, _memo), out = <PlacedPhoto>[];
  for (final (i, p) in photos.indexed) {
    if (i % 50 == 0) report(i);
    final ms = p.modified?.millisecondsSinceEpoch ?? 0, known = memo.entry(p.path);
    Object? value;
    if (known != null && known.$1 == p.size && known.$2 == ms) {
      value = known.$3;
    } else {
      final point = _pointOf(p.path);
      value = point == null ? null : [point.lat, point.lon];
      memo.put(p.path, value, size: p.size, modified: DateTime.fromMillisecondsSinceEpoch(ms));
    }
    if (value case [final num lat, final num lon]) out.add((item: p, lat: lat.toDouble(), lon: lon.toDouble()));
  }
  memo.save();
  return out;
}

({double lat, double lon})? _pointOf(String path) {
  try {
    final raf = File(path).openSync();
    try {
      // No JPEG o EXIF é o primeiro bloco; nos outros pode estar mais adiante.
      final jpeg = const {'jpg', 'jpeg'}.contains(extensionOf(path));
      return photoPoint(raf.readSync(jpeg ? 72 * 1024 : 1024 * 1024));
    } finally {
      raf.closeSync();
    }
  } on FileSystemException {
    return null;
  }
}

// ---- Contas do mapa (projeção de Mercator, a dos mapas da internet) ----

const tileSize = 256.0;
const maxLat = 85.05112878;

/// O ponto do mundo, de 0 a 1 nos dois sentidos.
ui.Offset project(double lat, double lon) {
  final s = sin(lat.clamp(-maxLat, maxLat) * pi / 180);
  return ui.Offset((lon + 180) / 360, .5 - log((1 + s) / (1 - s)) / (4 * pi));
}

({double lat, double lon}) unproject(ui.Offset p) =>
    (lat: atan((exp(pi * (1 - 2 * p.dy)) - exp(-pi * (1 - 2 * p.dy))) / 2) * 180 / pi, lon: p.dx * 360 - 180);

/// Fotos próximas na tela, mais novas primeiro. [at]: o meio delas, de 0 a 1.
typedef PhotoCluster = ({ui.Offset at, List<PlacedPhoto> photos});

/// Junta as fotos que ficariam a menos de [cell] pontos umas das outras no zoom [zoom], os grupos maiores primeiro.
List<PhotoCluster> clusterPhotos(List<PlacedPhoto> photos, double zoom, {double cell = 84}) {
  final world = tileSize * pow(2, zoom), step = cell / world;
  final cells = <(int, int), List<PlacedPhoto>>{};
  for (final p in photos) {
    final o = project(p.lat, p.lon);
    (cells[((o.dx / step).floor(), (o.dy / step).floor())] ??= []).add(p);
  }
  ui.Offset middle(List<PlacedPhoto> l) =>
      l.fold(ui.Offset.zero, (s, p) => s + project(p.lat, p.lon)) / l.length.toDouble();
  final groups = [for (final l in cells.values) (at: middle(l), photos: l)]
    ..sort((a, b) => b.photos.length.compareTo(a.photos.length));
  // A grade corta um lugar no meio: o vizinho pequeno entra no grande que estiver perto.
  final out = <PhotoCluster>[];
  for (final g in groups) {
    final near = out.indexWhere((o) => (o.at - g.at).distance < step * .75);
    if (near < 0) {
      out.add(g);
    } else {
      out[near] = (at: out[near].at, photos: [...out[near].photos, ...g.photos]);
    }
  }
  for (final o in out) {
    o.photos.sort((a, b) => (b.item.modified ?? DateTime(0)).compareTo(a.item.modified ?? DateTime(0)));
  }
  return out..sort((a, b) => b.photos.length.compareTo(a.photos.length));
}

/// O centro e o zoom que mostram [points] numa tela de [size].
({ui.Offset center, double zoom}) fitPoints(List<ui.Offset> points, ui.Size size, {double maxZoom = 13}) {
  var l = 1.0, t = 1.0, r = 0.0, b = 0.0;
  for (final p in points) {
    (l, t, r, b) = (min(l, p.dx), min(t, p.dy), max(r, p.dx), max(b, p.dy));
  }
  final w = max(r - l, 1e-9), h = max(b - t, 1e-9);
  final zoom = log(min(size.width / w, size.height / h) / tileSize) / ln2;
  return (center: ui.Offset((l + r) / 2, (t + b) / 2), zoom: zoom.clamp(1.0, maxZoom));
}

// ---- Nome do lugar ----

/// Cidades do app, em ordem de latitude.
class Places {
  Places(this._names, this._lat, this._lon);
  final List<String> _names;
  final List<int> _lat, _lon; // centésimos de grau

  static Future<Places>? _loaded;
  static Future<Places> load() => _loaded ??= () async {
    final data = await rootBundle.load('assets/cidades.gz');
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    return Isolate.run(() => parse(utf8.decode(gzip.decode(bytes))));
  }();

  static Places parse(String text) {
    final names = <String>[], lat = <int>[], lon = <int>[];
    for (final line in const LineSplitter().convert(text)) {
      final p = line.split('\t');
      if (p.length != 3) continue;
      names.add(p[0]);
      lat.add(int.parse(p[1]));
      lon.add(int.parse(p[2]));
    }
    return Places(names, lat, lon);
  }

  /// A cidade mais perto, até [km]; null no meio do nada.
  String? near(double lat, double lon, {double km = 60}) {
    final range = (km / 111 * 100).ceil(), y = (lat * 100).round();
    var lo = 0, hi = _lat.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      _lat[mid] < y - range ? lo = mid + 1 : hi = mid;
    }
    final k = cos(lat * pi / 180);
    String? best;
    var least = km / 111 * 100;
    for (var i = lo; i < _lat.length && _lat[i] <= y + range; i++) {
      var dx = (_lon[i] - lon * 100).abs();
      if (dx > 18000) dx = 36000 - dx; // dos dois lados da linha da data
      final far = sqrt(pow(dx * k, 2) + pow(_lat[i] - lat * 100, 2));
      if (far < least) (best, least) = (_names[i], far);
    }
    return best;
  }
}
