import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/faces.dart';
import '../../core/fs.dart';
import '../../core/id_photo.dart';
import '../../core/pdf_tools.dart' show photoToPdf;
import '../../core/photo_ai.dart';
import '../../core/photo_android.dart';
import '../../core/photo_out.dart';
import '../../l10n/l10n.dart';
import '../editors/photo_ai_page.dart' show preparePhotoModel;
import '../media/media_parts.dart' show MediaButton, MediaPair;
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'photo_parts.dart';

const _backs = [Color(0xFFFFFFFF), Color(0xFFE8EEF7), Color(0xFF5B8FD0), Color(0xFFC9C9C9)];

/// Foto de documento: enquadra o rosto, troca o fundo e monta a folha para imprimir.
class IdPhotoPage extends StatefulWidget {
  const IdPhotoPage({super.key, required this.path});
  final String path;

  @override
  State<IdPhotoPage> createState() => _IdPhotoPageState();
}

class _IdPhotoPageState extends State<IdPhotoPage> with PhotoWork {
  ui.Image? _photo, _cut;
  Offset _cutAt = Offset.zero;
  Face? _face;
  bool _broken = false, _noFace = false;
  var _size = IdPhotoSize.s3x4;
  Rect _crop = Rect.zero;
  Color? _back; // null: o fundo da própria foto
  Rect _cropStart = Rect.zero;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _photo?.dispose();
    _cut?.dispose();
    super.dispose();
  }

  Size get _photoSize => Size(_photo!.width.toDouble(), _photo!.height.toDouble());

  Future<void> _open() async {
    try {
      final photo = await decodePhoto(widget.path, 3000);
      if (!mounted) return photo.dispose();
      setState(() {
        _photo = photo;
        _crop = idCrop(_photoSize, _size, null);
      });
    } on Object {
      if (mounted) setState(() => _broken = true);
      return;
    }
    await _prepare(_backs.first);
  }

  /// Acha o rosto e troca o fundo por [back]. Quem não quiser baixar os modelos enquadra com os dedos.
  Future<void> _prepare(Color back) => doing(() async {
    final ready = await preparePhotoModel(
      context,
      PhotoModel.cutout,
      also: const [PhotoModel.faces],
      cancelled: () => stopped,
      onDownload: () => setState(() => workLabel = context.l10n.photoAiDownloading),
      onProgress: (p) {
        if (mounted) setState(() => workProgress = p);
      },
    );
    if (!ready || !mounted) return;
    setState(() {
      workLabel = context.l10n.photoAiWorking;
      workProgress = null;
    });
    if (_face == null && !_noFace) {
      final faces = await findFaces(_photo!);
      if (!mounted) return;
      // Com mais gente na foto, o rosto maior é o do documento.
      final face = faces.isEmpty ? null : faces.reduce((a, b) => b.box.height > a.box.height ? b : a);
      setState(() {
        _face = face;
        _noFace = face == null;
        if (face != null) _crop = idCrop(_photoSize, _size, face);
      });
    }
    if (_cut == null) {
      // Só a parte em volta da pessoa: o recorte sai mais preciso do que na foto inteira.
      final area = _crop.inflate(_crop.longestSide * .35).intersect(Offset.zero & _photoSize);
      final from = Rect.fromLTRB(
        area.left.floorToDouble(),
        area.top.floorToDouble(),
        area.right.floorToDouble(),
        area.bottom.floorToDouble(),
      );
      final piece = await renderImage(
        from.width.round(),
        from.height.round(),
        (c, all) => c.drawImageRect(_photo!, from, all, Paint()),
      );
      final ui.Image cut;
      try {
        cut = await removeBackground(piece);
      } finally {
        piece.dispose();
      }
      if (!mounted) return cut.dispose();
      _cut = cut;
      _cutAt = from.topLeft;
    }
    setState(() => _back = back);
  }, label: context.l10n.photoAiWorking);

  void _pickBack(Color? c) {
    if (c == null || _cut != null) {
      setState(() => _back = c);
    } else {
      _prepare(c);
    }
  }

  void _pickSize(IdPhotoSize s) => setState(() {
    _size = s;
    _crop = idCrop(_photoSize, s, _face);
  });

  ui.Image get _shown => _back == null ? _photo! : _cut!;
  Offset get _shownAt => _back == null ? Offset.zero : _cutAt;
  Color get _behind => _back ?? _backs.first;

  Future<Uint8List> _sheet() async {
    final sheet = idSheet(_size);
    final image = await renderImage(
      sheet.width,
      sheet.height,
      (c, _) => paintIdSheet(c, sheet, _shown, _crop, _behind, at: _shownAt),
    );
    try {
      return await encodeJpeg(image, quality: 96, dpi: idPhotoDpi);
    } finally {
      image.dispose();
    }
  }

  String _name(AppLocalizations l, {required bool sheet}) =>
      photoName(widget.path, (s) => sheet ? l.idSheetName(s, _label(l)) : l.idPhotoName(s, _label(l)));

  String _label(AppLocalizations l) => switch (_size) {
    IdPhotoSize.s3x4 => '3x4',
    IdPhotoSize.s5x7 => '5x7',
    IdPhotoSize.s2x2 => l.idInches,
  };

  Future<void> _save() => doing(() async {
    await savePhoto(await _sheet(), widget.path, _name(context.l10n, sheet: true));
  }, label: context.l10n.photoAiWorking);

  /// Só a foto, para quem vai mandar pela internet.
  Future<void> _saveOne() => doing(() async {
    final px = idPixels(_size);
    // O dobro da medida de impressão: serve também para formulários que pedem foto grande.
    final image = await renderImage(
      px.width * 2,
      px.height * 2,
      (c, all) => paintIdPhoto(c, all, _shown, _crop, _behind, at: _shownAt),
    );
    final bytes = await encodeJpeg(image, quality: 95, dpi: idPhotoDpi * 2);
    image.dispose();
    if (mounted) await savePhoto(bytes, widget.path, _name(context.l10n, sheet: false), close: false);
  }, label: context.l10n.photoAiWorking);

  Future<void> _print() => doing(() async {
    final sheet = idSheet(_size), name = _name(context.l10n, sheet: true).replaceAll('.jpg', '');
    final wide = sheet.width > sheet.height, file = joinPath((await work).path, 'folha.pdf');
    await photoToPdf(await _sheet(), sheet.width, sheet.height, wide ? 150 : 100, file);
    await printPdf(file, name, width: wide ? 150 : 100, height: wide ? 100 : 150);
  }, label: context.l10n.photoAiWorking);

  Widget _stage() => Center(
    child: AspectRatio(
      aspectRatio: _size.ratio,
      child: LayoutBuilder(
        builder: (_, box) => GestureDetector(
          onScaleStart: (_) => _cropStart = _crop,
          onScaleUpdate: (d) => setState(() {
            final k = _crop.width / box.maxWidth, least = _photoSize.shortestSide * .1;
            final w = (_cropStart.width / d.scale).clamp(least, max(least, _photoSize.longestSide * 1.5)).toDouble();
            final center = _crop.center - d.focalPointDelta * k;
            _crop = Rect.fromCenter(
              center: Offset(center.dx.clamp(0, _photoSize.width), center.dy.clamp(0, _photoSize.height)),
              width: w,
              height: w / _size.ratio,
            );
          }),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Semantics(
              label: context.l10n.idFrame,
              image: true,
              child: CustomPaint(
                size: Size.infinite,
                painter: _IdPainter(_shown, _crop, _behind, _shownAt, Theme.of(context).colorScheme.primary),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    if (_broken || _photo == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.idTitle)),
        body: _broken
            ? EmptyState(icon: Icons.broken_image_rounded, title: l.timelineOpenFailed(baseName(widget.path)))
            : const Center(child: CircularProgressIndicator()),
      );
    }
    final n = idSheet(_size).photos.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.idTitle),
        actions: [
          PopupMenuButton<void>(
            enabled: !busy,
            itemBuilder: (_) => [PopupMenuItem(onTap: _saveOne, child: Text(l.idSaveOne))],
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), child: _stage()),
                    ),
                    PhotoControls(
                      child: Column(
                        children: [
                          Text(
                            _noFace ? l.idNoFace : l.idHint,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 16,
                              children: [
                                PhotoSection(
                                  l.idBack,
                                  child: Wrap(
                                    spacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      for (final (i, c) in _backs.indexed)
                                        ColorDot(
                                          color: c,
                                          label: [l.greenWhite, l.colorIce, l.colorBlue, l.colorGrey][i],
                                          selected: c == _back,
                                          onTap: busy ? null : () => _pickBack(c),
                                        ),
                                      const SizedBox(width: 4),
                                      ChoiceChip(
                                        label: Text(l.idBackOriginal),
                                        selected: _back == null,
                                        onSelected: busy ? null : (_) => _pickBack(null),
                                      ),
                                    ],
                                  ),
                                ),
                                PhotoSection(
                                  l.idSize,
                                  child: PhotoSegments<IdPhotoSize>(
                                    values: {
                                      IdPhotoSize.s3x4: '3×4',
                                      IdPhotoSize.s5x7: '5×7',
                                      IdPhotoSize.s2x2: l.idInches,
                                    },
                                    value: _size,
                                    onChanged: busy ? null : _pickSize,
                                  ),
                                ),
                                Text(l.idSheet(n), style: const TextStyle(fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (Platform.isAndroid)
                      MediaPair(
                        icon: Icons.print_rounded,
                        label: l.print,
                        onTap: busy ? null : _print,
                        mainIcon: Icons.check_rounded,
                        mainLabel: l.idSaveSheet,
                        onMain: busy ? null : _save,
                      )
                    else
                      MediaButton(icon: Icons.check_rounded, label: l.idSaveSheet, onTap: busy ? null : _save),
                  ],
                ),
              ),
            ),
            if (busy)
              PhotoBusy(
                label: workLabel ?? l.photoAiWorking,
                progress: workProgress,
                onStop: workProgress == null ? null : () => stopped = true,
              ),
          ],
        ),
      ),
    );
  }
}

class _IdPainter extends CustomPainter {
  const _IdPainter(this.photo, this.crop, this.back, this.at, this.line);
  final ui.Image photo;
  final Rect crop;
  final Color back, line;
  final Offset at;

  @override
  void paint(Canvas canvas, Size size) {
    paintIdPhoto(canvas, Offset.zero & size, photo, crop, back, at: at);
    // O lugar da cabeça: 70% da altura, do topo do cabelo ao queixo.
    final head = Rect.fromLTWH(
      size.width / 2 - size.height * .255,
      size.height * .1,
      size.height * .51,
      size.height * .7,
    );
    final pen = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in (Path()..addOval(head)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_IdPainter old) => old.photo != photo || old.crop != crop || old.back != back;
}
