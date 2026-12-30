import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/apps.dart' show openUrl;
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/jobs.dart';
import '../../core/map_tiles.dart';
import '../../core/photo_map.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../analysis/items_page.dart';
import '../viewers/image_viewer.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';
import 'photo_parts.dart';

/// Explica o que sai do aparelho e, com o sim da pessoa, abre o mapa.
Future<void> photoMapFlow(BuildContext context, String root) async {
  final app = AppState.instance, l = context.l10n;
  if (!app.settings.photoMap) {
    if (!await confirm(context, l.mapAskTitle, l.mapAskBody, ok: l.mapAskOk)) return;
    app.updateSettings(app.settings.copyWith(photoMap: true));
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PhotoMapPage(root: root)));
}

/// As fotos no lugar em que foram tiradas.
class PhotoMapPage extends StatefulWidget {
  const PhotoMapPage({super.key, required this.root, this.tiles});
  final String root;
  final MapTiles? tiles; // testes

  @override
  State<PhotoMapPage> createState() => _PhotoMapPageState();
}

class _PhotoMapPageState extends State<PhotoMapPage> {
  Job<List<PlacedPhoto>>? _job;
  List<PlacedPhoto>? _photos;
  Places? _places;
  PhotoCluster? _shown;
  String? _error;
  int _done = 0, _total = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _job?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final service = StorageIndexService.instance;
    try {
      final all = await service.query(widget.root, placeablePhotosQuery(widget.root, AppState.instance.hiddenPaths));
      if (!mounted) return;
      setState(() => _total = all.length);
      final job = _job = placesJob(
        all,
        memoDir: service.storeDir,
        onProgress: (n) {
          if (mounted) setState(() => _done = n);
        },
      );
      final photos = await job.result;
      final places = await Places.load();
      if (!mounted) return;
      setState(() {
        _photos = photos;
        _places = places;
      });
    } on JobCancelled {
      // saiu da tela
    } on Object catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    }
  }

  String _name(PhotoCluster c, AppLocalizations l) {
    // O lugar da maioria das fotos do grupo, e não o do meio delas.
    final votes = <String, int>{};
    for (final p in c.photos.take(200)) {
      if (_places!.near(p.lat, p.lon) case final n?) votes[n] = (votes[n] ?? 0) + 1;
    }
    if (votes.isEmpty) return l.mapNoName;
    return votes.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  void _openAll(PhotoCluster c, String name) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ItemsPage.list(widget.root, name, context.l10n.mapTitle, [
        for (final p in c.photos) p.item,
      ], kind: FileKind.image),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, photos = _photos, scheme = Theme.of(context).colorScheme;
    final ready = photos != null && photos.isNotEmpty;
    return Scaffold(
      extendBodyBehindAppBar: ready,
      appBar: AppBar(title: Text(l.mapTitle), backgroundColor: ready ? scheme.surface.withValues(alpha: .82) : null),
      body: _error != null
          ? EmptyState(icon: Icons.error_outline_rounded, title: l.analysisFailedTitle, message: _error)
          : photos == null
          ? EmptyState(
              icon: Icons.map_rounded,
              title: l.mapReading,
              message: _total == 0 ? null : l.badProgress(formatCount(_done), formatCount(_total)),
              action: SizedBox(width: 200, child: LinearProgressIndicator(value: _total == 0 ? null : _done / _total)),
            )
          : photos.isEmpty
          ? EmptyState(icon: Icons.map_rounded, title: l.mapNone, message: l.mapNoneHint)
          : Column(
              children: [
                Expanded(
                  child: PhotoMap(
                    photos: photos,
                    tiles: widget.tiles,
                    shown: _shown,
                    onShow: (c) => setState(() => _shown = c),
                  ),
                ),
                if (_shown case final c?) _sheet(c, l, scheme),
              ],
            ),
    );
  }

  Widget _sheet(PhotoCluster c, AppLocalizations l, ColorScheme scheme) {
    final name = _name(c, l), paths = [for (final p in c.photos.take(500)) p.item.path];
    return Material(
      color: scheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 8, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$name · ${l.nPhotos(c.photos.length)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(onPressed: () => _openAll(c, name), child: Text(l.mapSeeAll)),
                ],
              ),
            ),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                itemCount: paths.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => SizedBox(
                  width: 78,
                  child: PhotoTile(
                    path: paths[i],
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ImageViewer(paths: paths, initial: paths[i]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// O mapa: arrasta, amplia com dois dedos, com toque duplo ou com a roda do mouse.
class PhotoMap extends StatefulWidget {
  const PhotoMap({super.key, required this.photos, required this.shown, required this.onShow, this.tiles});
  final List<PlacedPhoto> photos;
  final PhotoCluster? shown;
  final ValueChanged<PhotoCluster?> onShow;
  final MapTiles? tiles;

  @override
  State<PhotoMap> createState() => _PhotoMapState();
}

class _PhotoMapState extends State<PhotoMap> with SingleTickerProviderStateMixin {
  static const _maxZoom = 18.0, _maxImages = 160;
  late final MapTiles _tiles = widget.tiles ?? MapTiles();
  late final AnimationController _move = AnimationController(vsync: this)..addListener(_onMove);
  final _images = <(int, int, int), ui.Image?>{}; // null: pedido e ainda não veio
  final _failed = <(int, int, int), DateTime>{};
  Set<(int, int, int)> _wanted = const {};
  Timer? _again;
  Offset _center = const Offset(.5, .5);
  double _zoom = 2, _zoomStart = 2;
  Size _size = Size.zero;
  List<PhotoCluster> _clusters = const [];
  int _clusterZoom = -1;
  double _top = 0;
  (Offset, DateTime)? _tap; // o toque anterior
  (Offset, double, Offset, double)? _path; // de onde para onde a animação leva

  @override
  void dispose() {
    _again?.cancel();
    _move.dispose();
    if (widget.tiles == null) _tiles.close();
    for (final i in _images.values) {
      i?.dispose();
    }
    super.dispose();
  }

  double _world(double zoom) => tileSize * pow(2, zoom);

  double get _minZoom => max(1.0, log(max(_size.height, _size.width) / tileSize) / ln2);

  /// [top]: quanto do mapa fica atrás da barra do título.
  void _start(Size size, double top) {
    _top = top;
    final first = _size == Size.zero;
    _size = size;
    if (!first) return;
    // Onde está a maioria: uma foto isolada do outro lado do mundo não pode afastar o mapa inteiro.
    final main = clusterPhotos(widget.photos, 5).first.photos;
    final most = main.length > widget.photos.length * .6 ? main : widget.photos;
    final fit = fitPoints([
      for (final p in most) project(p.lat, p.lon),
    ], Size(max(80, size.width - 120), max(80, size.height - top - 160)));
    _zoom = fit.zoom;
    _center = fit.center - Offset(0, top / 2 / _world(_zoom)); // no meio do que fica abaixo da barra
    _clamp();
    _cluster();
    // Começa pelo lugar com mais fotos.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.shown == null) widget.onShow(_clusters.first);
    });
  }

  void _clamp() {
    _zoom = _zoom.clamp(_minZoom, _maxZoom);
    final half = _size.height / 2 / _world(_zoom);
    _center = Offset(_center.dx % 1.0, half >= .5 ? .5 : _center.dy.clamp(half, 1 - half));
  }

  /// Reagrupa só quando o zoom muda de nível: os grupos não ficam pulando durante o gesto.
  void _cluster() {
    final z = _zoom.round();
    if (z == _clusterZoom) return;
    _clusterZoom = z;
    _clusters = clusterPhotos(widget.photos, z.toDouble());
  }

  void _zoomAt(Offset at, double zoom) {
    final z = zoom.clamp(_minZoom, _maxZoom), mid = _size.center(Offset.zero);
    final under = _center + (at - mid) / _world(_zoom);
    _center = under - (at - mid) / _world(z);
    _zoom = z;
    _clamp();
    _cluster();
  }

  void _onMove() {
    final p = _path;
    if (p == null) return;
    final t = Curves.easeOutCubic.transform(_move.value);
    setState(() {
      _zoom = p.$2 + (p.$4 - p.$2) * t;
      _center = Offset.lerp(p.$1, p.$3, t)!;
      _clamp();
      _cluster();
    });
  }

  void _glide(Offset center, double zoom, {int ms = 320}) {
    _path = (_center, _zoom, center, zoom.clamp(_minZoom, _maxZoom));
    _move
      ..duration = Duration(milliseconds: ms)
      ..forward(from: 0);
  }

  void _tapCluster(PhotoCluster c) {
    widget.onShow(c);
    if (c.photos.length == 1) return;
    final points = [for (final p in c.photos) project(p.lat, p.lon)];
    final fit = fitPoints(points, Size(max(80, _size.width - 160), max(80, _size.height - _top - 160)), maxZoom: 17);
    if (fit.zoom > _zoom + .4) _glide(fit.center - Offset(0, _top / 2 / _world(fit.zoom)), fit.zoom);
  }

  /// Dois toques seguidos ampliam. À mão, porque o toque duplo do Flutter atrasaria o toque nas fotos.
  void _mapTap(TapUpDetails d) {
    final last = _tap, now = DateTime.now(), at = d.localPosition;
    _tap = (at, now);
    if (last == null || now.difference(last.$2).inMilliseconds > 300 || (last.$1 - at).distance > 60) return;
    _tap = null;
    final z = min(_maxZoom, _zoom + 1), off = at - _size.center(Offset.zero);
    _glide(_center + off / _world(_zoom) - off / _world(z), z);
  }

  /// Pede os quadros à vista e esquece os que estão longe.
  List<((int, int, int), Rect)> _visible() {
    final z = _zoom.round().clamp(0, MapTiles.maxZoom), n = 1 << z;
    final side = _world(_zoom) / n, mid = _size.center(Offset.zero), out = <((int, int, int), Rect)>[];
    final left = _center.dx * n - mid.dx / side, top = _center.dy * n - mid.dy / side;
    for (var y = max(0, top.floor()); y < min(n, (top + _size.height / side).ceil()); y++) {
      for (var x = left.floor(); x < (left + _size.width / side).ceil(); x++) {
        out.add(((z, x % n, y), Rect.fromLTWH((x - left) * side, (y - top) * side, side, side)));
      }
    }
    return out;
  }

  void _ask(List<((int, int, int), Rect)> visible) {
    final wanted = _wanted = {for (final (k, _) in visible) k};
    _tiles.keepOnly((z, x, y) => wanted.contains((z, x, y)));
    for (final (k, _) in visible) {
      if (_images.containsKey(k)) continue;
      final failed = _failed[k];
      if (failed != null && DateTime.now().difference(failed) < const Duration(seconds: 8)) continue;
      _images[k] = null;
      _fetch(k);
    }
    if (_images.length > _maxImages) {
      final far = _images.keys
          .where((k) => !wanted.contains(k) && _images[k] != null)
          .take(_images.length - _maxImages);
      for (final k in far.toList()) {
        _images.remove(k)?.dispose();
      }
    }
  }

  Future<void> _fetch((int, int, int) k) async {
    ui.Image? image;
    try {
      final Uint8List? bytes = await _tiles.tile(k.$1, k.$2, k.$3);
      if (bytes != null) {
        final codec = await ui.instantiateImageCodec(bytes);
        image = (await codec.getNextFrame()).image;
        codec.dispose();
      }
    } on Object catch (e) {
      debugPrint('mapa: $e');
    }
    if (!mounted) return image?.dispose();
    setState(() {
      if (image == null) {
        _images.remove(k);
        if (!_wanted.contains(k)) return; // saiu da tela antes de ser pedido
        _failed[k] = DateTime.now();
        _again ??= Timer(const Duration(seconds: 9), () {
          _again = null;
          if (mounted) setState(() {});
        });
      } else {
        _failed.remove(k);
        _images[k] = image;
      }
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.biggest.isEmpty) return const SizedBox.shrink();
      _start(box.biggest, MediaQuery.paddingOf(context).top);
      final l = context.l10n, scheme = Theme.of(context).colorScheme, dark = scheme.brightness == Brightness.dark;
      final visible = _visible();
      _ask(visible);
      final world = _world(_zoom), mid = _size.center(Offset.zero);
      return Listener(
        onPointerSignal: (e) {
          if (e is PointerScrollEvent) setState(() => _zoomAt(e.localPosition, _zoom - e.scrollDelta.dy / 240));
        },
        child: GestureDetector(
          onTapUp: _mapTap,
          onScaleStart: (_) {
            _move.stop();
            _zoomStart = _zoom;
          },
          onScaleUpdate: (d) => setState(() {
            _center -= d.focalPointDelta / _world(_zoom);
            _clamp();
            if (d.pointerCount > 1) _zoomAt(d.localFocalPoint, _zoomStart + log(d.scale) / ln2);
          }),
          onScaleEnd: (d) {
            final v = d.velocity.pixelsPerSecond;
            if (v.distance > 200) _glide(_center - v * .18 / _world(_zoom), _zoom, ms: 500);
          },
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _TilesPainter(visible, _images, dark: dark)),
                for (final c in _clusters.reversed) // os maiores por cima
                  if (_place(c.at, world, mid) case final o?)
                    Positioned(
                      left: o.dx - 34,
                      top: o.dy - 34,
                      child: _Marker(c, selected: _isShown(c), onTap: () => _tapCluster(c)),
                    ),
                // O crédito é obrigatório e precisa estar sempre à vista.
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Material(
                    color: scheme.surface.withValues(alpha: .8),
                    child: InkWell(
                      onTap: () => openUrl('https://www.openstreetmap.org/copyright'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Text(l.mapCredit, style: const TextStyle(fontSize: 11)),
                      ),
                    ),
                  ),
                ),
                if (_tiles.offline)
                  Align(
                    alignment: const Alignment(0, .85),
                    child: Material(
                      color: scheme.inverseSurface,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                        child: Text(l.mapOffline, style: TextStyle(color: scheme.onInverseSurface)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  bool _isShown(PhotoCluster c) =>
      widget.shown != null && widget.shown!.photos.first.item.path == c.photos.first.item.path;

  /// Onde o ponto cai na tela, pelo lado mais curto do mundo. null: fora da vista.
  Offset? _place(Offset at, double world, Offset mid) {
    var dx = at.dx - _center.dx;
    dx -= dx.roundToDouble();
    final o = mid + Offset(dx, at.dy - _center.dy) * world;
    return (Offset.zero & _size).inflate(40).contains(o) ? o : null;
  }
}

class _Marker extends StatelessWidget {
  const _Marker(this.cluster, {required this.selected, required this.onTap});
  final PhotoCluster cluster;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme, n = cluster.photos.length;
    return Semantics(
      label: context.l10n.nPhotos(n),
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 80,
          height: 72,
          child: Stack(
            children: [
              Positioned(
                left: 4,
                top: 8,
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: selected ? scheme.primary : Colors.white, width: 3),
                    boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 3))],
                    image: DecorationImage(
                      image: thumbImage(context, cluster.photos.first.item.path, 72),
                      fit: BoxFit.cover,
                      onError: (_, _) {},
                    ),
                  ),
                ),
              ),
              if (n > 1)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      formatCount(n),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: scheme.onPrimary),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TilesPainter extends CustomPainter {
  _TilesPainter(this.visible, this.images, {required this.dark});
  final List<((int, int, int), Rect)> visible;
  final Map<(int, int, int), ui.Image?> images;
  final bool dark;

  /// No tema escuro: claro e escuro trocados, com as cores mais quietas e um tom azulado.
  static const _night = ColorFilter.matrix([
    -.33, -.36, -.09, 0, 212, //
    -.27, -.44, -.09, 0, 222,
    -.25, -.36, -.17, 0, 232,
    0, 0, 0, 1, 0,
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = dark ? const Color(0xFF14202B) : const Color(0xFFE6E9EC));
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = dark ? _night : null;
    for (final (key, to) in visible) {
      final image = images[key];
      if (image != null) {
        canvas.drawImageRect(
          image,
          Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
          to.inflate(.3), // sem emendas claras entre os quadros
          paint,
        );
        continue;
      }
      // Enquanto não chega, um pedaço ampliado de um nível acima.
      final (z, x, y) = key;
      for (var up = 1; up <= 5 && z - up >= 0; up++) {
        final parent = images[(z - up, x >> up, y >> up)];
        if (parent == null) continue;
        final part = parent.width / (1 << up), mask = (1 << up) - 1;
        canvas.drawImageRect(
          parent,
          Rect.fromLTWH((x & mask) * part, (y & mask) * part, part, part),
          to.inflate(.3),
          paint,
        );
        break;
      }
    }
  }

  @override
  bool shouldRepaint(_TilesPainter old) => true;
}
