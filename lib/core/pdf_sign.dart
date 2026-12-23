import 'dart:ffi';
import 'dart:math';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:pdfium_dart/pdfium_dart.dart';
import 'package:pdfrx/pdfrx.dart';

import 'ink.dart';

// Grava assinatura, data e texto num PDF, pelo mesmo PDFium que o pdfrx usa e no processo dele (o PDFium não aceita
// duas chamadas ao mesmo tempo). O traço vira contorno vetorial; o texto, texto de verdade.

/// Texto que a fonte padrão do PDF não tem (japonês, emoji), já desenhado. Pixels BGRA.
typedef TextPicture = ({Uint8List bgra, int width, int height});

/// Algo posto numa página. Posição e tamanho em fração da página como ela aparece na tela.
class PdfMark {
  const PdfMark({
    required this.page,
    required this.x,
    required this.y,
    required this.width,
    required this.aspect,
    required this.color,
    this.ink,
    this.text,
    this.baseline = .8,
    this.picture,
  });

  final int page; // a partir de 0
  final double x, y; // canto de cima à esquerda, em fração da largura e da altura
  final double width; // em fração da largura da página
  final double aspect; // altura ÷ largura
  final int color; // 0xRRGGBB
  final Ink? ink;
  final String? text;
  final double baseline; // onde a linha do texto se apoia, em fração da altura da caixa
  final TextPicture? picture;
}

class PdfSignException implements Exception {
  const PdfSignException(this.password);

  /// Faltou a senha ou ela está errada; senão o arquivo não pôde ser alterado.
  final bool password;
}

/// A fonte padrão do PDF só cobre o alfabeto latino ocidental.
bool standardFontCovers(String text) => text.runes.every((c) => c >= 0x20 && c <= 0x7E || c >= 0xA0 && c <= 0xFF);

/// [pdf] com as [marks] gravadas. O conteúdo que já existia não é refeito: as mudanças vão para o fim do arquivo.
Future<Uint8List> stampPdf(Uint8List pdf, List<PdfMark> marks, {String? password}) async {
  await pdfrxFlutterInitialize();
  final r = await PdfrxEntryFunctions.instance.compute(_stamp, (pdf: pdf, marks: marks, password: password));
  if (r.bytes case final bytes?) return bytes;
  throw PdfSignException(r.error == FPDF_ERR_PASSWORD);
}

typedef _Job = ({Uint8List pdf, List<PdfMark> marks, String? password});

({Uint8List? bytes, int error}) _stamp(_Job job) => using((arena) {
  final lib = getPdfium(modulePath: Pdfrx.pdfiumModulePath);
  final source = arena<Uint8>(job.pdf.length)..asTypedList(job.pdf.length).setAll(0, job.pdf);
  final password = job.password == null ? nullptr : job.password!.toNativeUtf8(allocator: arena).cast<Char>();
  var doc = lib.FPDF_LoadMemDocument64(source.cast(), job.pdf.length, password);
  // No Windows o Dart pode zerar o "último erro" antes de ele ser lido; zero nunca é o motivo de uma falha.
  for (var i = 0; doc == nullptr; i++) {
    final error = lib.FPDF_GetLastError();
    if (error != 0 || i == 10) return (bytes: null, error: error);
    doc = lib.FPDF_LoadMemDocument64(source.cast(), job.pdf.length, password);
  }
  try {
    final byPage = <int, List<PdfMark>>{};
    for (final m in job.marks) {
      (byPage[m.page] ??= []).add(m);
    }
    final count = lib.FPDF_GetPageCount(doc), expected = <int, int>{};
    for (final MapEntry(key: index, value: marks) in byPage.entries) {
      final page = index < count ? lib.FPDF_LoadPage(doc, index) : nullptr;
      if (page == nullptr) return (bytes: null, error: FPDF_ERR_PAGE);
      final draw = _PageStamp(lib, arena, doc, page);
      marks.forEach(draw.add);
      final ok = lib.FPDFPage_GenerateContent(page) != 0;
      expected[index] = lib.FPDFPage_CountObjects(page);
      lib.FPDF_ClosePage(page);
      if (!ok) return (bytes: null, error: FPDF_ERR_PAGE);
    }
    // Acrescentar ao fim preserva o original byte a byte; se um arquivo torto não reabrir assim, grava inteiro.
    for (final flags in const [1, 2]) {
      final out = _save(lib, arena, doc, flags);
      if (out != null && _reopens(lib, out, password, count, expected)) return (bytes: out, error: 0);
    }
    return (bytes: null, error: FPDF_ERR_FILE);
  } finally {
    lib.FPDF_CloseDocument(doc);
  }
});

Uint8List? _save(PDFium lib, Arena arena, FPDF_DOCUMENT doc, int flags) {
  final out = BytesBuilder();
  int write(Pointer<FPDF_FILEWRITE> _, Pointer<Void> data, int size) {
    out.add(data.cast<Uint8>().asTypedList(size));
    return 1;
  }

  final callback = NativeCallable<Int Function(Pointer<FPDF_FILEWRITE>, Pointer<Void>, UnsignedLong)>.isolateLocal(
    write,
    exceptionalReturn: 0,
  );
  try {
    final to = arena<FPDF_FILEWRITE>();
    to.ref
      ..version = 1
      ..WriteBlock = callback.nativeFunction;
    return lib.FPDF_SaveAsCopy(doc, to, flags) == 0 ? null : out.takeBytes();
  } finally {
    callback.close();
  }
}

/// Confere o arquivo antes de entregar: abre, tem as mesmas páginas e as marcas estão lá.
bool _reopens(PDFium lib, Uint8List pdf, Pointer<Char> password, int count, Map<int, int> objects) => using((arena) {
  final data = arena<Uint8>(pdf.length)..asTypedList(pdf.length).setAll(0, pdf);
  final doc = lib.FPDF_LoadMemDocument64(data.cast(), pdf.length, password);
  if (doc == nullptr) return false;
  try {
    if (lib.FPDF_GetPageCount(doc) != count) return false;
    return objects.entries.every((e) {
      final page = lib.FPDF_LoadPage(doc, e.key);
      if (page == nullptr) return false;
      final n = lib.FPDFPage_CountObjects(page);
      lib.FPDF_ClosePage(page);
      return n >= e.value;
    });
  } finally {
    lib.FPDF_CloseDocument(doc);
  }
});

class _PageStamp {
  _PageStamp(this.lib, this.arena, this.doc, this.page) {
    // O PDFium converte da tela para a página já contando giro e recorte; três cantos definem a conta toda.
    const k = 1000000;
    Point<double> at(int x, int y) {
      final px = arena<Double>(), py = arena<Double>();
      lib.FPDF_DeviceToPage(page, 0, 0, k, k, 0, x, y, px, py);
      return Point(px.value, py.value);
    }

    origin = at(0, 0);
    across = at(k, 0) - origin;
    down = at(0, k) - origin;
  }

  final PDFium lib;
  final Arena arena;
  final FPDF_DOCUMENT doc;
  final FPDF_PAGE page;
  late final Point<double> origin, across, down;

  /// Ponto dentro da marca (0 a 1 na largura; mesma unidade na altura) em coordenadas da página.
  Point<double> _at(PdfMark m, double u, double v) =>
      origin + across * (m.x + m.width * u) + down * (m.y + m.width * v * across.magnitude / down.magnitude);

  void add(PdfMark m) {
    final object = switch (m) {
      PdfMark(:final ink?) => _ink(m, ink),
      PdfMark(:final picture?) => _picture(m, picture),
      PdfMark(:final text?) => _text(m, text),
      _ => nullptr,
    };
    if (object != nullptr) lib.FPDFPage_InsertObject(page, object);
  }

  void _paint(FPDF_PAGEOBJECT o, int c) => lib.FPDFPageObj_SetFillColor(o, c >> 16 & 255, c >> 8 & 255, c & 255, 255);

  FPDF_PAGEOBJECT _ink(PdfMark m, Ink ink) {
    final start = _at(m, 0, 0);
    final path = lib.FPDFPageObj_CreateNewPath(start.x, start.y);
    ink.outline(_PdfOutline(lib, path, (x, y) => _at(m, x, y)));
    lib.FPDFPath_SetDrawMode(path, FPDF_FILLMODE_WINDING, 0);
    _paint(path, m.color);
    return path;
  }

  FPDF_PAGEOBJECT _text(PdfMark m, String text) {
    final o = lib.FPDFPageObj_NewTextObj(doc, 'Helvetica'.toNativeUtf8(allocator: arena).cast(), 100);
    lib.FPDFText_SetText(o, text.toNativeUtf16(allocator: arena).cast());
    _paint(o, m.color);
    final b = arena<Float>(4);
    lib.FPDFPageObj_GetBounds(o, b, b + 1, b + 2, b + 3);
    final left = b[0], wide = max(1.0, b[2] - b[0]);
    // Mesma largura da caixa que a pessoa viu, apoiado na mesma linha.
    final s = m.width * across.magnitude / wide;
    final u = across * (s / across.magnitude), v = down * (-s / down.magnitude);
    final p = _at(m, 0, m.aspect * m.baseline) - u * left;
    lib.FPDFPageObj_Transform(o, u.x, u.y, v.x, v.y, p.x, p.y);
    return o;
  }

  FPDF_PAGEOBJECT _picture(PdfMark m, TextPicture t) {
    final o = lib.FPDFPageObj_NewImageObj(doc);
    final data = arena<Uint8>(t.bgra.length)..asTypedList(t.bgra.length).setAll(0, t.bgra);
    final bitmap = lib.FPDFBitmap_CreateEx(t.width, t.height, FPDFBitmap_BGRA, data.cast(), t.width * 4);
    final pages = arena<FPDF_PAGE>()..value = page;
    lib.FPDFImageObj_SetBitmap(pages, 1, o, bitmap);
    lib.FPDFBitmap_Destroy(bitmap);
    final p = _at(m, 0, m.aspect), u = _at(m, 1, m.aspect) - p, v = _at(m, 0, 0) - p;
    lib.FPDFPageObj_Transform(o, u.x, u.y, v.x, v.y, p.x, p.y);
    return o;
  }
}

class _PdfOutline implements OutlineSink {
  _PdfOutline(this.lib, this.path, this.map);
  final PDFium lib;
  final FPDF_PAGEOBJECT path;
  final Point<double> Function(double x, double y) map;

  @override
  void moveTo(double x, double y) {
    final p = map(x, y);
    lib.FPDFPath_MoveTo(path, p.x, p.y);
  }

  @override
  void lineTo(double x, double y) {
    final p = map(x, y);
    lib.FPDFPath_LineTo(path, p.x, p.y);
  }

  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) {
    final a = map(x1, y1), b = map(x2, y2), c = map(x3, y3);
    lib.FPDFPath_BezierTo(path, a.x, a.y, b.x, b.y, c.x, c.y);
  }

  @override
  void close() => lib.FPDFPath_Close(path);
}
