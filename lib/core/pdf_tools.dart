import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';

import 'fs.dart';
import 'jobs.dart';
import '../l10n/l10n.dart';

// Juntar PDFs, extrair páginas e criar PDF a partir de fotos. As chamadas ao PDFium (pdfrx) ficam
// no isolate principal (o pdfrx já usa um worker próprio); só a preparação das fotos vai para um Job.

const _a4Width = 595.0; // pontos (1/72 pol.)
const _maxImageSide = 2000; // px: foto de 12 MP+ viraria um PDF enorme sem ganho de leitura

typedef PreparedImage = (Uint8List jpeg, int width, int height);

/// Decodifica, aplica a rotação do EXIF (o PDF ignora EXIF: a foto sairia deitada), reduz se for
/// grande e codifica em JPEG. Roda num isolate.
List<PreparedImage> prepareImagesForPdf(List<String> paths, Report report) {
  final out = <PreparedImage>[];
  for (final p in paths) {
    final decoded = img.decodeImage(File(p).readAsBytesSync());
    if (decoded == null) throw FormatException(currentL10n.corePdfImageUnsupported(baseName(p)));
    var image = img.bakeOrientation(decoded);
    final longest = max(image.width, image.height);
    if (longest > _maxImageSide) {
      image = image.width >= image.height
          ? img.copyResize(image, width: _maxImageSide)
          : img.copyResize(image, height: _maxImageSide);
    }
    out.add((Uint8List.fromList(img.encodeJpg(image, quality: 85)), image.width, image.height));
    report(out.length);
  }
  return out;
}

Job<List<PreparedImage>> prepareImagesJob(List<String> paths, void Function(int) onProgress) =>
    Job.start((r) => prepareImagesForPdf(paths, r), onProgress: onProgress);

Future<void> _disposeAll(Iterable<PdfDocument> docs) async {
  for (final d in docs) {
    await d.dispose();
  }
}

/// Junta [paths] (na ordem) em [out].
Future<void> mergePdfs(List<String> paths, String out) async {
  await pdfrxFlutterInitialize(); // não é iniciado na abertura do app (main.dart)
  final docs = <PdfDocument>[];
  try {
    for (final p in paths) {
      docs.add(await PdfDocument.openFile(p));
    }
    final merged = await PdfDocument.createNew(sourceName: baseName(out));
    docs.add(merged);
    merged.pages = [for (final d in docs.take(docs.length - 1)) ...d.pages];
    await writeAtomic(out, await merged.encodePdf());
  } finally {
    await _disposeAll(docs);
  }
}

/// Cria [out] só com as [pages] (a partir de 1, na ordem dada) de [path].
Future<void> extractPdfPages(String path, List<int> pages, String out) async {
  await pdfrxFlutterInitialize(); // não é iniciado na abertura do app (main.dart)
  final docs = <PdfDocument>[];
  try {
    final src = await PdfDocument.openFile(path);
    docs.add(src);
    final dst = await PdfDocument.createNew(sourceName: baseName(out));
    docs.add(dst);
    dst.pages = [for (final n in pages) src.pages[n - 1]];
    await writeAtomic(out, await dst.encodePdf());
  } finally {
    await _disposeAll(docs);
  }
}

/// Um PDF com uma página por foto, cada página na largura do A4 e na proporção da foto.
Future<void> imagesToPdf(List<PreparedImage> images, String out) async {
  await pdfrxFlutterInitialize(); // não é iniciado na abertura do app (main.dart)
  final docs = <PdfDocument>[];
  try {
    for (final (jpeg, w, h) in images) {
      docs.add(await PdfDocument.createFromJpegData(jpeg, width: _a4Width, height: _a4Width * h / w, sourceName: 'p'));
    }
    final dst = await PdfDocument.createNew(sourceName: baseName(out));
    docs.add(dst);
    dst.pages = [for (final d in docs.take(docs.length - 1)) d.pages.first];
    await writeAtomic(out, await dst.encodePdf());
  } finally {
    await _disposeAll(docs);
  }
}

/// Um PDF de uma página do tamanho do papel: [width] milímetros de largura, com a foto de ponta a ponta. Impresso em
/// 100%, sai na medida certa.
Future<void> photoToPdf(Uint8List jpeg, int w, int h, int width, String out) async {
  await pdfrxFlutterInitialize();
  final points = width / 25.4 * 72;
  final doc = await PdfDocument.createFromJpegData(jpeg, width: points, height: points * h / w, sourceName: 'foto');
  try {
    await writeAtomic(out, await doc.encodePdf());
  } finally {
    await doc.dispose();
  }
}
