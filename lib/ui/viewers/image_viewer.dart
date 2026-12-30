import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/heic.dart';
import '../../core/image_rotate.dart';
import '../../core/platform_bridge.dart';
import '../../core/shrink.dart' show shrinkableExts;
import '../../core/storage_index_service.dart';
import '../../core/trash.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../browser/details_sheet.dart';
import '../browser/entry_more_actions.dart';
import '../editors/image_editor_page.dart';
import '../editors/photo_ai_page.dart';
import '../text_reader/photo_text_page.dart';
import '../photos/collage_page.dart' show collageExts;
import '../photos/heic_page.dart';
import '../photos/hide_faces_page.dart';
import '../photos/id_photo_page.dart';
import '../photos/qr_page.dart';
import '../vault/vault_open.dart';
import '../photo_location_ui.dart' show withoutLocation;
import '../shrink/shrink_photos_page.dart';
import '../whatsapp/sticker_page.dart';
import '../print/print_flow.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// Intervalos do slideshow, em segundos (os mesmos do ES).
const slideIntervals = [1, 3, 5, 10, 15];

/// Galeria em tela cheia: deslize entre as imagens da pasta, pinça ou toque duplo para zoom,
/// toque para esconder a barra. Slideshow, girar, "Definir como", detalhes e excluir com desfazer.
class ImageViewer extends StatefulWidget {
  const ImageViewer({super.key, required this.paths, required this.initial, this.marks = const {}});

  /// Linhas de texto a destacar em cada foto (os 4 cantos, de 0 a 1): o que a busca achou.
  final Map<String, List<List<double>>> marks;
  final List<String> paths;
  final String initial;

  @override
  State<ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<ImageViewer> {
  late final PageController _pages;
  late List<String> _paths = List.of(widget.paths);
  late int _index;
  bool _chrome = true;
  final _zoom = TransformationController();
  bool _zoomed = false;
  Timer? _slideshow;
  int _version = 0; // muda depois de girar: força recarregar a imagem do disco
  Offset _tapAt = Offset.zero;
  late final _stripScroll = ScrollController(initialScrollOffset: (_index * 52.0 - 120).clamp(0, double.infinity));

  String get _path => _paths[_index];

  @override
  void initState() {
    super.initState();
    _index = _paths.indexOf(widget.initial).clamp(0, _paths.length - 1);
    _pages = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _slideshow?.cancel();
    _pages.dispose();
    _zoom.dispose();
    _stripScroll.dispose();
    super.dispose();
  }

  void _resetZoom() {
    _zoom.value = Matrix4.identity();
    if (_zoomed) setState(() => _zoomed = false);
  }

  void _toggleZoom() {
    if (_zoomed) return _resetZoom();
    const scale = 2.5;
    final p = _tapAt;
    _zoom.value = Matrix4.identity()
      ..translateByDouble(-p.dx * (scale - 1), -p.dy * (scale - 1), 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
    setState(() => _zoomed = true);
  }

  void _startSlideshow(int seconds) {
    _slideshow?.cancel();
    _resetZoom();
    setState(() => _chrome = false);
    _slideshow = Timer.periodic(Duration(seconds: seconds), (_) {
      if (!mounted || _paths.length < 2) return _stopSlideshow();
      final next = (_index + 1) % _paths.length;
      next == 0
          ? _pages.jumpToPage(0)
          : _pages.nextPage(duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);
    });
  }

  void _stopSlideshow() {
    _slideshow?.cancel();
    _slideshow = null;
    if (mounted) setState(() => _chrome = true);
  }

  Future<void> _rotate() async {
    final path = _path;
    try {
      await rotateImageFile(path, 90);
    } on Object catch (e) {
      if (mounted) showSnack(context, context.l10n.viewerImageRotateError(describeError(e)));
      return;
    }
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages(); // a foto aberta é "viva": sem isso o Image.file reaproveita a versão antiga
    await scanMedia([path]);
    StorageIndexService.instance.markDirty([path]);
    if (mounted) setState(() => _version++);
  }

  Future<void> _details() async {
    final e = await statEntry(_path);
    if (e != null && mounted) await showDetails(context, e);
  }

  /// Sempre para a lixeira (dá para desfazer); some da galeria na hora.
  Future<void> _delete() async {
    final path = _path;
    // A lixeira guardaria a cópia decifrada, e o arquivo continuaria no cofre.
    if (VaultOpen.contains(path)) return showSnack(context, context.l10n.vaultDeleteFromList);
    final at = _index;
    final app = AppState.instance;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final TrashItem item;
    try {
      item = await app.trash.moveToTrash(path);
    } on FileSystemException catch (e) {
      if (mounted) showSnack(context, l10n.viewerImageDeleteError(e.message));
      return;
    }
    StorageIndexService.instance.markDirty([path]);
    BrowserController.instance.refresh();
    if (_paths.length == 1) {
      if (mounted) Navigator.pop(context);
    } else {
      setState(() {
        _paths = [..._paths]..removeAt(at);
        _index = at.clamp(0, _paths.length - 1);
      });
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.viewerImageMovedToTrash(baseName(path))),
          action: SnackBarAction(
            label: l10n.viewerUndo,
            onPressed: () async {
              final back = await app.trash.restore(item);
              StorageIndexService.instance.markDirty([back]);
              BrowserController.instance.refresh();
              if (!mounted) return;
              setState(() => _paths = [..._paths]..insert(at.clamp(0, _paths.length), back));
              _pages.jumpToPage(at.clamp(0, _paths.length - 1));
            },
          ),
        ),
      );
  }

  void _go(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  void _menu(String action) => switch (action) {
    'qr' => _go(QrPage(path: _path)),
    'faces' => _go(HideFacesPage(path: _path)),
    'id' => _go(IdPhotoPage(path: _path)),
    'heic' => _go(HeicPage(paths: [_path])),
    'shrink' => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShrinkPhotosPage(paths: [_path]))),
    'sticker' => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StickerPage(path: _path))),
    'rotate' => _rotate(),
    'ai' => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PhotoAiPage(path: _path))),
    'print' => printFlow(context, [_path]),
    'setAs' => setAsFlow(context, _path),
    'details' => _details(),
    'delete' => _delete(),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final path = _path;
    final ext = extensionOf(path);
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: _chrome
          ? AppBar(
              backgroundColor: Colors.black54,
              foregroundColor: Colors.white,
              iconTheme: const IconThemeData(color: Colors.white),
              actionsIconTheme: const IconThemeData(color: Colors.white), // no tema claro sumiam no preto
              title: Text(baseName(path), style: const TextStyle(color: Colors.white, fontSize: 16)),
              actions: [
                Center(
                  child: Text('${_index + 1}/${_paths.length}', style: const TextStyle(color: Colors.white70)),
                ),
                if (_paths.length > 1)
                  PopupMenuButton<int>(
                    tooltip: context.l10n.viewerSlideshow,
                    icon: const LineIcon(Icons.slideshow_rounded),
                    onSelected: _startSlideshow,
                    itemBuilder: (_) => [
                      for (final s in slideIntervals)
                        PopupMenuItem(value: s, child: Text(context.l10n.viewerSlideshowEvery(s))),
                    ],
                  ),
                // Foto do cofre: o nome não pode ir para as configurações, que não são cifradas.
                if (!VaultOpen.contains(path))
                  ListenableBuilder(
                    listenable: AppState.instance,
                    builder: (context, _) {
                      final fav = AppState.instance.isFavoritePhoto(path);
                      return IconButton(
                        tooltip: fav ? context.l10n.galleryFavoriteRemove : context.l10n.galleryFavoriteAdd,
                        isSelected: fav,
                        icon: LineIcon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded),
                        onPressed: () => AppState.instance.toggleFavoritePhoto(path),
                      );
                    },
                  ),
                IconButton(
                  tooltip: context.l10n.share,
                  icon: const LineIcon(Icons.share_rounded),
                  onPressed: () async {
                    final ready = await withoutLocation(context, [path]);
                    if (ready != null) await SharePlus.instance.share(ShareParams(files: [XFile(ready.first)]));
                  },
                ),
                if (editableImageExts.contains(ext))
                  IconButton(
                    tooltip: context.l10n.viewerEdit,
                    icon: const LineIcon(Icons.edit_rounded),
                    onPressed: () => editImageFlow(context, path),
                  ),
                PopupMenuButton<String>(
                  tooltip: context.l10n.viewerMoreOptions,
                  onSelected: _menu,
                  itemBuilder: (_) => [
                    if (qrExts.contains(ext)) PopupMenuItem(value: 'qr', child: Text(context.l10n.qrMenu)),
                    if (collageExts.contains(ext) && !VaultOpen.contains(path)) ...[
                      PopupMenuItem(value: 'faces', child: Text(context.l10n.facesTitle)),
                      PopupMenuItem(value: 'id', child: Text(context.l10n.idTitle)),
                    ],
                    if (heicSupported && heicExts.contains(ext) && !VaultOpen.contains(path))
                      PopupMenuItem(value: 'heic', child: Text(context.l10n.heicTitle)),
                    if (shrinkableExts.contains(ext) && !VaultOpen.contains(path)) // a cópia sairia do cofre
                      PopupMenuItem(value: 'shrink', child: Text(context.l10n.shrinkTool)),
                    if (Platform.isAndroid && editableImageExts.contains(ext) && !VaultOpen.contains(path))
                      PopupMenuItem(value: 'sticker', child: Text(context.l10n.stickerTool)),
                    if (rotatableExts.contains(ext))
                      PopupMenuItem(value: 'rotate', child: Text(context.l10n.viewerImageRotateSave)),
                    if (editableImageExts.contains(ext))
                      PopupMenuItem(value: 'ai', child: Text(context.l10n.photoAiTitle)),
                    if (printable([path])) PopupMenuItem(value: 'print', child: Text(context.l10n.printTitle)),
                    if (Platform.isAndroid) PopupMenuItem(value: 'setAs', child: Text(context.l10n.viewerSetAs)),
                    PopupMenuItem(value: 'details', child: Text(context.l10n.details)),
                    PopupMenuItem(value: 'delete', child: Text(context.l10n.delete)),
                  ],
                ),
              ],
            )
          : null,
      body: Stack(
        children: [
          GestureDetector(
            onTap: () => _slideshow != null ? _stopSlideshow() : setState(() => _chrome = !_chrome),
            onDoubleTapDown: (d) => _tapAt = d.localPosition,
            onDoubleTap: _toggleZoom,
            child: PageView.builder(
              controller: _pages,
              // Com zoom, arrastar move a foto em vez de trocar de página.
              physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
              itemCount: _paths.length,
              onPageChanged: (i) {
                _resetZoom();
                setState(() => _index = i);
              },
              itemBuilder: (context, i) => InteractiveViewer(
                transformationController: i == _index ? _zoom : null,
                maxScale: 8,
                onInteractionEnd: (_) {
                  final zoomed = _zoom.value.getMaxScaleOnAxis() > 1.01;
                  if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
                },
                child: Center(
                  child: CustomPaint(
                    foregroundPainter: _version > 0 || widget.marks[_paths[i]] == null
                        ? null // girada agora: os cantos já não valem
                        : _MarksPainter(widget.marks[_paths[i]]!),
                    child: Image.file(
                      File(_paths[i]),
                      key: ValueKey('${_paths[i]}#$_version'),
                      fit: BoxFit.contain,
                      // Limita a decodificação à resolução da tela (fotos enormes não estouram a memória).
                      cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context) * 2)
                          .round(),
                      errorBuilder: (_, _, _) =>
                          const LineIcon(Icons.broken_image_rounded, color: Colors.white54, size: 64),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_chrome)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (_readable(ext))
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            shape: const StadiumBorder(side: BorderSide(color: Colors.white24)),
                            backgroundColor: const Color(0xE6151515),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => photoTextFlow(context, path),
                          icon: const LineIcon(Icons.format_shapes_rounded, size: 20),
                          label: Text(context.l10n.readerCopyText),
                        ),
                      ),
                    if (_paths.length > 1) _strip(),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// GIF e SVG ficam de fora: animação e desenho não são foto de texto.
  static bool _readable(String ext) => !const {'gif', 'svg'}.contains(ext);

  /// Tira de miniaturas: toque para pular para a foto.
  Widget _strip() => Container(
    height: 64,
    color: Colors.black54,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      itemCount: _paths.length,
      controller: _stripScroll,
      itemBuilder: (context, i) => Padding(
        padding: const EdgeInsets.only(right: 4),
        child: GestureDetector(
          onTap: () => _pages.jumpToPage(i),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: i == _index ? Colors.white : Colors.transparent, width: 2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: FileIcon(path: _paths[i], isDir: false, size: 48),
          ),
        ),
      ),
    ),
  );
}

class _MarksPainter extends CustomPainter {
  const _MarksPainter(this.marks);
  final List<List<double>> marks;

  @override
  void paint(Canvas canvas, Size size) {
    const color = Color(0xFF6CB4FF);
    final fill = Paint()..color = color.withValues(alpha: .35);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.5;
    for (final m in marks) {
      final path = Path()
        ..addPolygon([for (var i = 0; i < 8; i += 2) Offset(m[i] * size.width, m[i + 1] * size.height)], true);
      canvas
        ..drawPath(path, fill)
        ..drawPath(path, line);
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) => old.marks != marks;
}
