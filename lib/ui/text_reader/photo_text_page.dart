import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/fs.dart';
import '../../core/photo_ai.dart' show decodePhoto;
import '../../core/photo_text.dart';
import '../../core/text_finds.dart';
import '../../l10n/l10n.dart';
import '../vault/vault_open.dart';
import '../widgets/line_icon.dart';
import 'reader_common.dart';
import 'text_result_page.dart';

/// "Copiar texto" de uma foto: pergunta antes de baixar o leitor e abre a leitura.
Future<void> photoTextFlow(BuildContext context, String path) async {
  if (!await askTextReader(context) || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PhotoTextPage(path: path)));
}

/// As linhas achadas ficam marcadas na foto: toque ou arraste para escolher, ou copie tudo.
class PhotoTextPage extends StatefulWidget {
  const PhotoTextPage({super.key, required this.path});
  final String path;

  @override
  State<PhotoTextPage> createState() => _PhotoTextPageState();
}

class _PhotoTextPageState extends State<PhotoTextPage> {
  ui.Image? _photo;
  List<TextLine>? _lines;
  List<TextFind> _finds = const [];
  final _picked = <int>{};
  Set<int> _before = const {}; // o que já estava marcado quando o dedo começou a arrastar
  int? _from;
  final _view = TransformationController();
  bool _zoomed = false;
  double? _progress;
  bool _downloading = false, _failed = false, _gone = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _gone = true;
    _view.dispose();
    if (_lines != null || _failed) _photo?.dispose(); // lendo ainda: quem lê solta no fim
    super.dispose();
  }

  void _step(double p) {
    if (mounted) setState(() => _progress = p);
  }

  Future<void> _start() async {
    setState(() {
      _failed = false;
      _progress = null;
    });
    final reader = TextReader.instance;
    TextEngine? engine;
    var ok = false;
    try {
      final has = await reader.missing() == 0;
      // Com o leitor já baixado, ele abre enquanto a foto é decodificada.
      final opening = has ? reader.open() : null;
      opening?.then((e) => engine = e).ignore();
      final photo = _photo ??= await decodePhoto(widget.path);
      if (_gone) {
        await opening;
        return;
      }
      setState(() {});
      if (!has) {
        if (_gone) return;
        setState(() => _downloading = true);
        await reader.download(onProgress: _step, cancelled: () => _gone);
      }
      if (_gone) return;
      setState(() {
        _downloading = false;
        _progress = null;
      });
      final ready = engine = await (opening ?? reader.open());
      final lines = await readPhotoText(photo, ready, onProgress: _step, cancelled: () => _gone);
      if (_gone) return;
      ok = true;
      setState(() {
        _lines = lines;
        _finds = findInText(joinLines(lines));
      });
    } on Object catch (e) {
      debugPrint('Texto da foto: $e');
      if (mounted) {
        ok = true;
        setState(() {
          _failed = true;
          _downloading = false;
        });
      }
    } finally {
      await engine?.close();
      if (!ok) _photo?.dispose();
    }
  }

  List<TextLine> get _chosen => _picked.isEmpty ? _lines! : [for (final i in _picked.toList()..sort()) _lines![i]];
  String get _text => joinLines(_chosen);

  void _openText() {
    final path = widget.path;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TextResultPage(
          text: _text,
          name: baseName(path).replaceFirst(RegExp(r'\.[^.]+$'), ''),
          // Foto do cofre é uma cópia temporária: salvar ao lado dela perderia o texto.
          dir: VaultOpen.contains(path) ? null : parentOf(path),
        ),
      ),
    );
  }

  /// A linha em [at] (em pontos da foto), com folga de [slack] em volta. Null = nenhuma por perto.
  int? _hit(Offset at, double slack) {
    int? best;
    var near = slack;
    for (final (i, l) in _lines!.indexed) {
      final u = Offset(cos(l.angle), sin(l.angle)), d = at - l.center;
      final dx = max(0.0, (d.dx * u.dx + d.dy * u.dy).abs() - l.width / 2);
      final dy = max(0.0, (d.dy * u.dx - d.dx * u.dy).abs() - l.height / 2);
      final far = Offset(dx, dy).distance;
      if (far < near) {
        near = far;
        best = i;
      }
    }
    return best;
  }

  void _tap(int? i) {
    if (i == null) return;
    setState(() => _picked.remove(i) || _picked.add(i));
  }

  void _dragStart(int? i) {
    _from = i;
    _before = {..._picked};
    if (i != null) setState(() => _picked.add(i));
  }

  /// Como selecionar um texto: tudo o que está entre onde o dedo começou e onde está.
  void _dragTo(int? i) {
    if (i == null) return;
    final from = _from ??= i;
    setState(
      () => _picked
        ..clear()
        ..addAll(_before)
        ..addAll([for (var k = min(from, i); k <= max(from, i); k++) k]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, lines = _lines, found = lines != null && lines.isNotEmpty;
    return PopScope(
      canPop: _picked.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_picked.clear);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: l.close,
            icon: const LineIcon(Icons.close_rounded),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(found ? l.readerLines(_picked.isEmpty ? lines.length : _picked.length) : l.readerCopyText),
          actions: [
            if (found)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .45),
                child: TextButton(
                  onPressed: _picked.isEmpty ? _openText : () => setState(_picked.clear),
                  child: Text(
                    _picked.isEmpty ? l.readerSeeText : l.clear,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ColoredBox(color: Colors.black, child: _photo == null ? const SizedBox.expand() : _picture()),
              ),
              _bottom(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _picture() {
    final photo = _photo!, lines = _lines ?? const <TextLine>[];
    return InteractiveViewer(
      transformationController: _view,
      maxScale: 8,
      panEnabled: _zoomed, // sem zoom, um dedo escolhe as linhas
      onInteractionEnd: (_) {
        final zoomed = _view.value.getMaxScaleOnAxis() > 1.01;
        if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
      },
      child: Center(
        child: AspectRatio(
          aspectRatio: photo.width / photo.height,
          child: LayoutBuilder(
            builder: (context, c) {
              final k = photo.width / c.maxWidth;
              int? at(Offset p, [double slack = 14]) => _hit(p * k, slack * k / _view.value.getMaxScaleOnAxis());
              final ready = lines.isNotEmpty;
              return GestureDetector(
                dragStartBehavior: DragStartBehavior.down, // conta a linha em que o dedo encostou
                onTapUp: ready ? (d) => _tap(at(d.localPosition)) : null,
                onPanStart: ready && !_zoomed ? (d) => _dragStart(at(d.localPosition)) : null,
                onPanUpdate: ready && !_zoomed ? (d) => _dragTo(at(d.localPosition, 40)) : null,
                onLongPressStart: ready ? (d) => _dragStart(at(d.localPosition)) : null,
                onLongPressMoveUpdate: ready ? (d) => _dragTo(at(d.localPosition, 40)) : null,
                child: CustomPaint(
                  foregroundPainter: _LinesPainter(lines, {..._picked}, 1 / k, Theme.of(context).colorScheme.primary),
                  child: RawImage(image: photo, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _bottom() {
    final l = context.l10n, scheme = Theme.of(context).colorScheme, lines = _lines;
    if (_failed) {
      return _Message(
        l.photoAiFailed,
        button: ReaderButton(label: l.retry, main: true, onPressed: _start),
      );
    }
    if (lines == null) {
      return _Message(
        _downloading ? l.photoAiDownloading : l.readerReading,
        button: LinearProgressIndicator(value: _progress),
      );
    }
    if (lines.isEmpty) return _Message(l.readerNothing, hint: l.readerNothingHint);
    // Mesma altura com e sem linhas marcadas: se mudasse, a foto se mexeria embaixo do dedo no meio do arraste.
    final slot = MediaQuery.textScalerOf(context).scale(84).clamp(84.0, 132.0);
    final none = _picked.isEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: slot,
          child: none
              ? Align(alignment: Alignment.bottomLeft, child: FindChips(_finds))
              : Container(
                  margin: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    border: Border.all(color: scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Text(_text, style: const TextStyle(fontSize: 13.5, height: 1.45)),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Row(
            spacing: 12,
            children: [
              if (!none)
                Expanded(
                  child: ReaderButton(
                    label: l.share,
                    icon: Icons.share_rounded,
                    onPressed: () => SharePlus.instance.share(ShareParams(text: _text)),
                  ),
                ),
              Expanded(
                child: CopyButton(label: none ? l.readerCopyAll : l.copy, text: _text),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.hint, this.button});
  final String text;
  final String? hint;
  final Widget? button;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        if (hint case final h?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              h,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
        if (button case final b?) Padding(padding: const EdgeInsets.only(top: 14), child: b),
      ],
    ),
  );
}

class _LinesPainter extends CustomPainter {
  const _LinesPainter(this.lines, this.picked, this.scale, this.color);
  final List<TextLine> lines;
  final Set<int> picked;
  final double scale;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: .7);
    for (final (i, l) in lines.indexed) {
      final h = l.height * scale;
      final box = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: l.width * scale, height: h),
        Radius.circular(min(6, h / 4)),
      );
      canvas
        ..save()
        ..translate(l.center.dx * scale, l.center.dy * scale)
        ..rotate(l.angle)
        ..drawRRect(box, Paint()..color = color.withValues(alpha: picked.contains(i) ? .5 : .16))
        ..drawRRect(box, line..strokeWidth = picked.contains(i) ? 1.5 : .8)
        ..restore();
    }
  }

  // O leitor de tela ouve cada linha e pode ler o texto sem passar pela tela de texto.
  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (_) => [
        for (final (i, l) in lines.indexed)
          CustomPainterSemantics(
            rect: Rect.fromPoints(l.corners[0] * scale, l.corners[2] * scale),
            properties: SemanticsProperties(
              label: l.text,
              selected: picked.contains(i),
              textDirection: TextDirection.ltr,
            ),
          ),
      ];

  @override
  bool shouldRepaint(_LinesPainter old) =>
      old.lines != lines || old.scale != scale || old.color != color || !_same(old.picked, picked);
  @override
  bool shouldRebuildSemantics(_LinesPainter old) => shouldRepaint(old);

  static bool _same(Set<int> a, Set<int> b) => a.length == b.length && a.containsAll(b);
}
