import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' hide Ink;
import 'package:pdfrx/pdfrx.dart';

import '../../core/ink.dart';
import '../../core/pdf_sign.dart';
import '../../core/saved_inks.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';
import 'ink_view.dart';
import 'sign_draw_page.dart';
import 'sign_sheets.dart';

/// Assinatura, data ou texto numa página, em fração do tamanho dela.
class SignMark {
  const SignMark({
    required this.id,
    required this.page,
    required this.x,
    required this.y,
    required this.width,
    required this.aspect,
    required this.color,
    this.ink,
    this.text,
    this.baseline = .8,
  });

  final int id;
  final int page; // a partir de 0
  final double x, y, width, aspect;
  final int color;
  final Ink? ink;
  final String? text;
  final double baseline;

  SignMark at({int? id, int? page, double? x, double? y, double? width}) => SignMark(
    id: id ?? this.id,
    page: page ?? this.page,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    aspect: aspect,
    color: color,
    ink: ink,
    text: text,
    baseline: baseline,
  );
}

/// As marcas do documento, a selecionada e o desfazer.
class SignMarks extends ChangeNotifier {
  List<SignMark> _items = const [];
  final _past = <List<SignMark>>[];
  int _next = 0;
  int? _selected;

  List<SignMark> get items => _items;
  bool get canUndo => _past.isNotEmpty;
  SignMark? get selected => _items.where((m) => m.id == _selected).firstOrNull;

  void select(int? id) {
    if (_selected == id) return;
    _selected = id;
    notifyListeners();
  }

  void _set(List<SignMark> next) {
    _items = next;
    notifyListeners();
  }

  /// Guarda como está para o desfazer; chamado uma vez no começo de cada arrasto.
  void checkpoint() => _past.add(_items);

  /// [m] logo abaixo do que já estiver no lugar dela, se couber na página.
  SignMark beside(SignMark m, double ratio) {
    Rect box(SignMark o) => Rect.fromLTWH(o.x, o.y, o.width, o.width * o.aspect * ratio);
    var at = m;
    for (var i = 0; i < 20; i++) {
      final hit = _items.where((o) => o.page == m.page && box(o).overlaps(box(at))).firstOrNull;
      if (hit == null) return at;
      at = at.at(y: box(hit).bottom + .02);
      if (box(at).bottom > 1) return m;
    }
    return m;
  }

  void add(SignMark m) {
    checkpoint();
    _selected = ++_next;
    _set([..._items, m.at(id: _next)]);
  }

  void remove(SignMark m) {
    checkpoint();
    _set([
      for (final o in _items)
        if (o.id != m.id) o,
    ]);
  }

  /// Move ou redimensiona sem sair da página. [ratio]: largura ÷ altura da página.
  void place(int id, double ratio, {double dx = 0, double dy = 0, double grow = 0}) => _set([
    for (final o in _items) o.id == id ? keepInside(o.at(x: o.x + dx, y: o.y + dy, width: o.width + grow), ratio) : o,
  ]);

  /// Põe [m] no mesmo lugar em [pages] (a dele fica). Quem já tem a mesma marca ali não ganha outra.
  void repeat(SignMark m, Set<int> pages, double Function(int page) ratio) {
    checkpoint();
    bool same(SignMark o) => o.ink == m.ink && o.text == m.text && (o.x - m.x).abs() < .01 && (o.y - m.y).abs() < .01;
    _set([
      ..._items,
      for (final p in pages)
        if (p != m.page && !_items.any((o) => o.page == p && same(o))) keepInside(m.at(id: ++_next, page: p), ratio(p)),
    ]);
  }

  void undo() {
    if (_past.isNotEmpty) _set(_past.removeLast());
  }

  static SignMark keepInside(SignMark m, double ratio) {
    final w = m.width.clamp(.03, min(1.0, 1 / (m.aspect * ratio))).toDouble();
    return m.at(
      width: w,
      x: m.x.clamp(0.0, 1 - w).toDouble(),
      y: m.y.clamp(0.0, max(0.0, 1 - w * m.aspect * ratio)).toDouble(),
    );
  }
}

/// Assina o PDF em [path]. Devolve o caminho do arquivo assinado, ou null se não salvou.
Future<String?> signPdfFlow(BuildContext context, String path, {String? password}) async {
  final nav = Navigator.of(context);
  final Uint8List bytes;
  try {
    bytes = await File(path).readAsBytes();
    await SavedInks.instance.load();
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.toolsPdfFailed(describeError(e)));
    return null;
  }
  return nav.push<String>(
    MaterialPageRoute(
      builder: (_) => SignPage(path: path, bytes: bytes, password: password),
    ),
  );
}

class SignPage extends StatefulWidget {
  const SignPage({super.key, required this.path, required this.bytes, this.password});
  final String path;
  final Uint8List bytes;
  final String? password;

  @override
  State<SignPage> createState() => _SignPageState();
}

class _SignPageState extends State<SignPage> {
  final _ctrl = PdfViewerController();
  final _marks = SignMarks();
  late String? _password = widget.password;
  late final _source = 'assinar:${widget.path}:${identityHashCode(this)}';
  bool _ready = false;

  @override
  void dispose() {
    _marks.dispose();
    super.dispose();
  }

  double _ratio(int page) {
    final p = _ctrl.document.pages[page];
    return p.width / p.height;
  }

  /// No meio do pedaço de página que está na tela.
  void _put({required double width, required double aspect, required int color, Ink? ink, String? text, double? base}) {
    final page = (_ctrl.pageNumber ?? 1) - 1, sheet = _ctrl.layout.pageLayouts[page];
    final seen = sheet.intersect(_ctrl.visibleRect);
    final c = (seen.width > 0 && seen.height > 0 ? seen : sheet).center;
    final w = min(width, .9), h = w * aspect * _ratio(page);
    final mark = SignMarks.keepInside(
      SignMark(
        id: 0,
        page: page,
        x: (c.dx - sheet.left) / sheet.width - w / 2,
        y: (c.dy - sheet.top) / sheet.height - h / 2,
        width: w,
        aspect: aspect,
        color: color,
        ink: ink,
        text: text,
        baseline: base ?? .8,
      ),
      _ratio(page),
    );
    _marks.add(_marks.beside(mark, _ratio(page)));
  }

  int get _ink => _marks.items.lastOrNull?.color ?? SavedInks.instance.items.firstOrNull?.color ?? inkColors.last;

  void _putInk(Ink ink, int color, bool initials) => _put(
    // Rabisco alto e estreito não vira uma assinatura gigante.
    width: (initials ? .14 : .34) / max(1, ink.height * 1.6),
    aspect: ink.height,
    color: color,
    ink: ink,
  );

  void _putText(String text) {
    final m = measureMarkText(text);
    final page = _ctrl.document.pages[(_ctrl.pageNumber ?? 1) - 1];
    // 12 pontos, o tamanho comum de um documento.
    _put(width: m.width * 12 / page.width, aspect: m.height / m.width, color: _ink, text: text, base: m.baseline);
  }

  Future<void> _draw() async {
    final r = await drawSignature(context);
    if (r != null && mounted) _putInk(r.ink, r.color, r.initials);
  }

  Future<void> _choose() async {
    if (SavedInks.instance.items.isEmpty) return _draw();
    final r = await showSignSheet(context, today: _today());
    if (!mounted) return;
    switch (r) {
      case SignPickInk(:final saved):
        _putInk(saved.ink, saved.color, saved.initials);
      case SignPickNew():
        await _draw();
      case SignPickDate():
        _putText(_today());
      case SignPickText():
        await _text();
      case null:
    }
  }

  String _today() => DateFormat.yMd(Localizations.localeOf(context).toString()).format(DateTime.now());

  Future<void> _text() async {
    final l = context.l10n;
    final t = await promptText(
      context,
      l.signText,
      label: l.signTextHint,
      ok: l.signPut,
      validate: (t) => t.trim().isEmpty ? l.signTextEmpty : null,
    );
    if (t != null && mounted) _putText(t);
  }

  Future<void> _repeat() async {
    final m = _marks.selected;
    if (m == null) return showSnack(context, context.l10n.signSelectFirst);
    final pages = await showRepeatSheet(context, _ctrl.document, m);
    if (pages != null) _marks.repeat(m, pages, _ratio);
  }

  Future<List<PdfMark>> _forPdf() async => [
    for (final m in _marks.items)
      PdfMark(
        page: m.page,
        x: m.x,
        y: m.y,
        width: m.width,
        aspect: m.aspect,
        color: m.color,
        ink: m.ink,
        text: m.text,
        baseline: m.baseline,
        picture: m.text != null && !standardFontCovers(m.text!) ? await pictureOfText(m.text!, m.color) : null,
      ),
  ];

  Future<void> _finish() async {
    _marks.select(null);
    final saved = await showSaveSignedSheet(
      context,
      path: widget.path,
      original: widget.bytes,
      sign: () async => stampPdf(widget.bytes, await _forPdf(), password: _password),
    );
    if (saved != null && mounted) Navigator.pop(context, saved);
  }

  Future<String?> _askPassword() async {
    // A senha que o leitor já tinha vale uma vez; se não abrir, pergunta.
    if (_password case final known? when !_tried) {
      _tried = true;
      return known;
    }
    return _password = await promptText(
      context,
      context.l10n.viewerPdfProtected,
      label: context.l10n.viewerPassword,
      ok: context.l10n.open,
      obscure: true,
    );
  }

  bool _tried = false;

  // Fixo: trocar os parâmetros refaria o leitor a cada toque.
  late final _params = PdfViewerParams(
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    textSelectionParams: const PdfTextSelectionParams(enabled: false),
    onViewerReady: (_, _) {
      if (!mounted || _ready) return;
      setState(() => _ready = true);
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _choose() : null);
    },
    pageOverlaysBuilder: (_, rect, page) => [
      Positioned.fill(
        child: _PageMarks(marks: _marks, page: page.pageNumber - 1, size: rect.size),
      ),
    ],
    errorBannerBuilder: (context, _, _, _) => EmptyState(
      icon: Icons.picture_as_pdf_rounded,
      title: context.l10n.viewerPdfOpenError,
      message: context.l10n.viewerPdfOpenErrorHint,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ListenableBuilder(
      listenable: _marks,
      builder: (context, viewer) => PopScope(
        canPop: _marks.items.isEmpty,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final nav = Navigator.of(context);
          if (await confirm(context, l.signDiscardTitle, l.signDiscardMessage, ok: l.scanDiscard, destructive: true)) {
            nav.pop();
          }
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(l.signTitle),
            actions: [
              IconButton(
                tooltip: l.viewerUndo,
                onPressed: _marks.canUndo ? _marks.undo : null,
                icon: const LineIcon(Icons.undo_rounded),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(child: viewer!),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Row(
                    children: [
                      _tool(Icons.edit_rounded, l.signSignature, _choose),
                      _tool(Icons.calendar_today_rounded, l.signDate, () => _putText(_today())),
                      _tool(Icons.title_rounded, l.signText, _text),
                      if (_ready && _ctrl.isReady && _ctrl.document.pages.length > 1)
                        _tool(Icons.copy_all_rounded, l.signRepeat, _repeat),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _marks.items.isEmpty ? null : _finish,
                    icon: const LineIcon(Icons.check_rounded, size: 20),
                    label: Text(l.signFinish),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      child: PdfViewer.data(
        widget.bytes,
        sourceName: _source,
        controller: _ctrl,
        passwordProvider: _askPassword,
        params: _params,
      ),
    );
  }

  Widget _tool(IconData icon, String label, VoidCallback onTap) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _ready ? onTap : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            LineIcon(icon, size: 22),
            const SizedBox(height: 4),
            FittedBox(
              child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
      ),
    ),
  );
}

const _textStyle = TextStyle(fontFamily: 'Inter', fontSize: 100, height: 1.2, letterSpacing: 0);

TextPainter _layout(String text, int color) => TextPainter(
  text: TextSpan(
    text: text,
    style: _textStyle.copyWith(color: Color(0xFF000000 | color)),
  ),
  textDirection: ui.TextDirection.ltr,
  maxLines: 1,
)..layout();

/// Medidas do texto com letra de tamanho 1; [baseline] em fração da altura.
({double width, double height, double baseline}) measureMarkText(String text) {
  final p = _layout(text, 0);
  final r = (
    width: max(p.width, 1) / 100,
    height: p.height / 100,
    baseline: p.computeDistanceToActualBaseline(TextBaseline.alphabetic) / p.height,
  );
  p.dispose();
  return r;
}

/// O texto desenhado, para o que a fonte padrão do PDF não tem.
Future<TextPicture> pictureOfText(String text, int color) async {
  final p = _layout(text, color), recorder = ui.PictureRecorder();
  final k = min(1.6, 4000 / max(1, p.width));
  p.paint(Canvas(recorder)..scale(k), Offset.zero);
  final w = max(1, (p.width * k).ceil()), h = max(1, (p.height * k).ceil());
  p.dispose();
  final picture = recorder.endRecording(), image = await picture.toImage(w, h);
  picture.dispose();
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer.asUint8List();
  image.dispose();
  for (var i = 0; i < data.length; i += 4) {
    final r = data[i];
    data[i] = data[i + 2];
    data[i + 2] = r;
  }
  return (bgra: data, width: w, height: h);
}

/// O desenho de uma marca, na largura dada.
class MarkView extends StatelessWidget {
  const MarkView(this.mark, {super.key});
  final SignMark mark;

  @override
  Widget build(BuildContext context) => mark.ink != null
      ? InkView(ink: mark.ink!, color: mark.color)
      : FittedBox(
          child: Text(
            mark.text!,
            maxLines: 1,
            softWrap: false,
            textScaler: TextScaler.noScaling,
            style: _textStyle.copyWith(color: Color(0xFF000000 | mark.color)),
          ),
        );
}

/// As marcas de uma página, por cima dela.
class _PageMarks extends StatelessWidget {
  const _PageMarks({required this.marks, required this.page, required this.size});
  final SignMarks marks;
  final int page;
  final Size size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: marks,
    builder: (context, _) => Stack(
      clipBehavior: Clip.none,
      children: [
        for (final m in marks.items)
          if (m.page == page) _MarkBox(key: ValueKey(m.id), marks: marks, mark: m, page: size),
      ],
    ),
  );
}

class _MarkBox extends StatelessWidget {
  const _MarkBox({super.key, required this.marks, required this.mark, required this.page});
  final SignMarks marks;
  final SignMark mark;
  final Size page;

  static const _pad = 40.0; // área em volta, onde ficam os botões
  static const _handle = 40.0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, on = marks.selected?.id == mark.id;
    final w = mark.width * page.width, h = w * mark.aspect, ratio = page.width / page.height;
    final left = mark.x * page.width, top = mark.y * page.height;
    // Marca baixa (um texto): os botões vão para fora dela. Na beirada da página, voltam para dentro, senão metade
    // ficaria fora do alcance do dedo.
    final out = h < 60 ? 12.0 : 0.0, edge = min(14.0, page.width / 2);
    double inside(double v, double size, double from) => v.clamp(edge, size - edge) - from + _pad - _handle / 2;
    final close = (inside(left - out, page.width, left), inside(top - out, page.height, top));
    final grow = (inside(left + w + out, page.width, left), inside(top + h + out, page.height, top));
    // A borda de toque tem pelo menos o tamanho de um dedo.
    final sideGap = min(_pad, (w + _pad * 2 - 48) / 2), topGap = min(_pad, (h + _pad * 2 - 48) / 2);
    return Positioned(
      left: mark.x * page.width - _pad,
      top: mark.y * page.height - _pad,
      width: w + _pad * 2,
      height: h + _pad * 2,
      child: Stack(
        children: [
          Positioned.fill(
            left: sideGap,
            right: sideGap,
            top: topGap,
            bottom: topGap,
            child: Semantics(
              label: mark.text ?? l.signSignature,
              selected: on,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => marks.select(on ? null : mark.id),
                onPanStart: (_) {
                  marks
                    ..checkpoint()
                    ..select(mark.id);
                },
                onPanUpdate: (d) =>
                    marks.place(mark.id, ratio, dx: d.delta.dx / page.width, dy: d.delta.dy / page.height),
              ),
            ),
          ),
          Positioned(
            left: _pad,
            top: _pad,
            width: w,
            height: h,
            child: IgnorePointer(child: MarkView(mark)),
          ),
          if (on) ...[
            Positioned(
              left: _pad - 4,
              top: _pad - 4,
              width: w + 8,
              height: h + 8,
              child: const IgnorePointer(child: CustomPaint(painter: _Dashes())),
            ),
            Positioned(
              left: close.$1,
              top: close.$2,
              child: _Handle(
                icon: Icons.close_rounded,
                color: const Color(0xFFE5484D),
                ink: Colors.white,
                label: l.delete,
                onTap: () => marks.remove(mark),
              ),
            ),
            Positioned(
              left: grow.$1,
              top: grow.$2,
              child: GestureDetector(
                onPanStart: (_) => marks.checkpoint(),
                // Pela diagonal: cresce tanto puxando para o lado quanto para baixo.
                onPanUpdate: (d) =>
                    marks.place(mark.id, ratio, grow: (d.delta.dx + d.delta.dy * w / max(h, w * .3)) / 2 / page.width),
                child: _Handle(
                  icon: Icons.open_in_full_rounded,
                  color: const Color(0xFF6CB4FF),
                  ink: const Color(0xFF04111F),
                  label: l.signResize,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle({required this.icon, required this.color, required this.ink, required this.label, this.onTap});
  final IconData icon;
  final Color color, ink;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: _MarkBox._handle,
        child: Center(
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: LineIcon(icon, size: 15, color: ink, stroke: 2.4),
          ),
        ),
      ),
    ),
  );
}

class _Dashes extends CustomPainter {
  const _Dashes();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF2F7DE0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final box = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)));
    for (final m in box.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => false;
}
