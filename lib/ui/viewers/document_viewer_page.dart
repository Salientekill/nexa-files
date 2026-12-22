import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/docx.dart' show DocxParagraph;
import '../../core/documents/doc97.dart';
import '../../core/documents/epub.dart';
import '../../core/documents/photo_preview.dart';
import '../../core/documents/pptx.dart';
import '../../core/documents/xlsx.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart' show openExternally;
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

const _rawPhotos = {'raw', 'cr2', 'nef', 'arw', 'dng'};

/// Fotos que o Flutter não abre direto: aparecem pela prévia.
const previewPhotos = {'psd', ..._rawPhotos};

/// Documentos que esta tela mostra, só para leitura.
const viewableDocuments = {'xlsx', 'pptx', 'epub', 'doc', ...previewPhotos};

const _maxFile = 300 << 20;

typedef _Photo = ({Uint8List bytes, int turns});

/// Fora da classe: a closure do isolate não pode levar a tela junto.
Future<Object> _read(String path, String ext, bool dayFirst) => Isolate.run(() async {
  if (_rawPhotos.contains(ext)) {
    final (bytes, turns) = await rawPreview(path);
    return (bytes: bytes, turns: turns);
  }
  final file = File(path);
  if (await file.length() > _maxFile) throw const FormatException('arquivo grande demais');
  final bytes = await file.readAsBytes();
  return switch (ext) {
    'xlsx' => readXlsx(bytes, dayFirst: dayFirst),
    'pptx' => readPptx(bytes),
    'epub' => readEpub(bytes),
    'psd' => (bytes: psdPreview(bytes), turns: 0),
    _ => readDoc(bytes),
  };
});

/// Leitura de planilhas, apresentações, livros, .doc antigos e fotos PSD/RAW sem sair do app.
class DocumentViewerPage extends StatefulWidget {
  const DocumentViewerPage({super.key, required this.path});
  final String path;

  @override
  State<DocumentViewerPage> createState() => _DocumentViewerPageState();
}

class _DocumentViewerPageState extends State<DocumentViewerPage> {
  late final _content = _read(widget.path, extensionOf(widget.path), currentL10n.localeName.startsWith('pt'));
  double _scale = 1;

  void _zoom(double by) => setState(() => _scale = (_scale + by).clamp(.7, 2.2));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FutureBuilder<Object>(
      future: _content,
      builder: (context, snap) {
        final content = snap.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(baseName(widget.path), maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              if (content is List) ...[
                IconButton(
                  tooltip: l10n.docSmaller,
                  icon: const LineIcon(Icons.text_decrease_rounded),
                  onPressed: () => _zoom(-.15),
                ),
                IconButton(
                  tooltip: l10n.docLarger,
                  icon: const LineIcon(Icons.text_increase_rounded),
                  onPressed: () => _zoom(.15),
                ),
              ],
              IconButton(
                tooltip: l10n.netOpenInOther,
                icon: const LineIcon(Icons.open_in_new_rounded),
                onPressed: () => openExternally(context, widget.path),
              ),
            ],
          ),
          body: snap.hasError
              ? EmptyState(
                  icon: Icons.description_outlined,
                  title: l10n.docCannotOpen,
                  message: l10n.docCannotOpenHint,
                  action: FilledButton.tonal(
                    onPressed: () => openExternally(context, widget.path),
                    child: Text(l10n.netOpenInOther),
                  ),
                )
              : switch (content) {
                  null => const Center(child: CircularProgressIndicator()),
                  final List<Sheet> sheets => _Sheets(sheets, _scale),
                  final List<Chapter> chapters => _Book(chapters, _scale),
                  final List<DocxParagraph> text => _Text([for (final p in text) BookBlock.text(p)], _scale),
                  final Deck deck => _Slides(deck),
                  final _Photo photo => InteractiveViewer(
                    maxScale: 12,
                    child: Center(
                      child: RotatedBox(quarterTurns: photo.turns, child: _image(photo.bytes)),
                    ),
                  ),
                  _ => const SizedBox(),
                },
        );
      },
    );
  }
}

Widget _image(Uint8List bytes, {BoxFit? fit}) => Image.memory(
  bytes,
  fit: fit,
  gaplessPlayback: true,
  errorBuilder: (_, _, _) => const LineIcon(Icons.broken_image_outlined, size: 48),
);

class _Sheets extends StatefulWidget {
  const _Sheets(this.sheets, this.scale);
  final List<Sheet> sheets;
  final double scale;

  @override
  State<_Sheets> createState() => _SheetsState();
}

class _SheetsState extends State<_Sheets> {
  int _index = 0;
  late final _widths = [for (final s in widget.sheets) columnWidths(s)];

  @override
  Widget build(BuildContext context) {
    if (widget.sheets.isEmpty) return EmptyState(icon: Icons.grid_on_rounded, title: context.l10n.docEmpty);
    final sheet = widget.sheets[_index];
    return Column(
      children: [
        if (sheet.truncated)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(context.l10n.docSheetCut(maxSheetRows), style: Theme.of(context).textTheme.bodySmall),
          ),
        Expanded(
          child: sheet.rows.isEmpty
              ? EmptyState(icon: Icons.grid_on_rounded, title: context.l10n.docEmpty)
              : _Grid(sheet, _widths[_index], widget.scale, key: ValueKey(_index)),
        ),
        if (widget.sheets.length > 1)
          SafeArea(
            top: false,
            child: SizedBox(
              height: 56,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                itemCount: widget.sheets.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, i) => ChoiceChip(
                  label: Text(widget.sheets[i].name),
                  selected: i == _index,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _index = i),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Só as linhas à vista são montadas; a tabela inteira rola para os lados junto com o cabeçalho.
class _Grid extends StatelessWidget {
  const _Grid(this.sheet, this.widths, this.scale, {super.key});
  final Sheet sheet;
  final List<int> widths;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = MediaQuery.textScalerOf(context).scale(13 * scale);
    final line = BorderSide(color: scheme.outlineVariant, width: .5);
    final sizes = [for (final w in widths) w * text * .58 + 20];
    final gutter = '${sheet.rows.length}'.length * text * .62 + 18;

    Widget cell(String value, double width, {bool head = false}) => Container(
      width: width,
      alignment: head ? Alignment.center : Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: head ? scheme.surfaceContainerHigh : null,
        border: Border(right: line, bottom: line),
      ),
      child: Text(
        value.replaceAll('\n', ' '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontSize: text, color: head ? scheme.onSurfaceVariant : null),
      ),
    );

    // Célula cortada: tocar na linha mostra os valores inteiros.
    void show(int row) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        builder: (_, scroll) => ListView(
          controller: scroll,
          children: [
            for (final (i, v) in sheet.rows[row].indexed)
              if (v.isNotEmpty) ListTile(title: SelectableText(v), subtitle: Text('${columnName(i)}${row + 1}')),
          ],
        ),
      ),
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: gutter + sizes.fold(0.0, (a, b) => a + b),
        child: Column(
          children: [
            SizedBox(
              height: text * 2,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cell('', gutter, head: true),
                  for (final (i, w) in sizes.indexed) cell(columnName(i), w, head: true),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemExtent: text * 2.5,
                itemCount: sheet.rows.length,
                itemBuilder: (_, r) => InkWell(
                  onTap: sheet.rows[r].isEmpty ? null : () => show(r),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      cell('${r + 1}', gutter, head: true),
                      for (final (i, w) in sizes.indexed) cell(sheet.rows[r].elementAtOrNull(i) ?? '', w),
                    ],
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

/// Texto corrido com imagens, em largura confortável também no PC.
class _Text extends StatelessWidget {
  const _Text(this.blocks, this.scale);
  final List<BookBlock> blocks;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final side = max(20.0, (MediaQuery.sizeOf(context).width - 760) / 2);
    return SelectionArea(
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(side, 12, side, 48),
        itemCount: blocks.length,
        itemBuilder: (_, i) {
          final image = blocks[i].image, p = blocks[i].paragraph;
          if (image != null) {
            return Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: _image(image));
          }
          final heading = p!.heading;
          final size = (heading == 0 ? 17.0 : 28.0 - heading * 3) * scale;
          return Padding(
            padding: EdgeInsets.only(top: heading > 0 ? 20 : 0, bottom: 12, left: p.list == null ? 0 : 12),
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: size,
                  height: heading == 0 ? 1.55 : 1.25,
                  fontWeight: heading == 0 ? null : FontWeight.w700,
                ),
                children: [
                  if (p.list != null) const TextSpan(text: '•  '),
                  for (final r in p.runs)
                    TextSpan(
                      text: r.text,
                      style: TextStyle(
                        fontWeight: r.bold ? FontWeight.w700 : null,
                        fontStyle: r.italic ? FontStyle.italic : null,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Um capítulo por vez: deslizar passa, e o nome embaixo abre o sumário.
class _Book extends StatefulWidget {
  const _Book(this.chapters, this.scale);
  final List<Chapter> chapters;
  final double scale;

  @override
  State<_Book> createState() => _BookState();
}

class _BookState extends State<_Book> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  String _title(int i) => widget.chapters[i].title ?? context.l10n.docPart(i + 1);

  Future<void> _summary() async {
    final i = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        builder: (_, scroll) => ListView.builder(
          controller: scroll,
          itemCount: widget.chapters.length,
          itemBuilder: (_, i) =>
              ListTile(title: Text(_title(i)), selected: i == _index, onTap: () => Navigator.pop(ctx, i)),
        ),
      ),
    );
    if (i != null && mounted) _pages.jumpToPage(i);
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.chapters.length - 1;
    void go(int i) => _pages.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pages,
            itemCount: widget.chapters.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) => _Text(widget.chapters[i].blocks, widget.scale),
          ),
        ),
        SafeArea(
          top: false,
          child: Row(
            children: [
              IconButton(
                tooltip: context.l10n.docPrevious,
                icon: const LineIcon(Icons.chevron_left_rounded),
                onPressed: _index == 0 ? null : () => go(_index - 1),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: _summary,
                  icon: const LineIcon(Icons.toc_rounded),
                  label: Text(_title(_index), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              Text('${_index + 1}/${last + 1}'),
              IconButton(
                tooltip: context.l10n.docNext,
                icon: const LineIcon(Icons.chevron_right_rounded),
                onPressed: _index == last ? null : () => go(_index + 1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Slides extends StatelessWidget {
  const _Slides(this.deck);
  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final side = max(12.0, (MediaQuery.sizeOf(context).width - 960) / 2);
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(side, 4, side, 32),
      itemCount: deck.slides.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.all(8),
            child: Text(context.l10n.docSlidesHint, style: Theme.of(context).textTheme.bodySmall),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: deck.aspect,
                  child: ColoredBox(color: Colors.white, child: _slide(deck.slides[i - 1])),
                ),
              ),
              Padding(padding: const EdgeInsets.all(6), child: Text('$i/${deck.slides.length}')),
            ],
          ),
        );
      },
    );
  }

  Widget _slide(List<SlideBox> boxes) => LayoutBuilder(
    builder: (_, c) {
      final point = c.maxWidth / deck.widthPoints;
      return Stack(
        children: [
          for (final b in boxes)
            Positioned(
              left: b.x * c.maxWidth,
              top: b.y * c.maxHeight,
              width: b.w * c.maxWidth,
              height: b.h * c.maxHeight,
              child: b.image != null ? _image(b.image!, fit: BoxFit.fill) : _words(b, point, b.w * c.maxWidth),
            ),
        ],
      );
    },
  );

  /// O texto encolhe se não couber: as letras daqui não têm a mesma largura das do PowerPoint.
  Widget _words(SlideBox b, double point, double width) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final l in b.lines)
            Text(
              l.bullet ? '• ${l.text}' : l.text,
              textScaler: TextScaler.noScaling,
              textAlign: switch (l.align) {
                'ctr' => TextAlign.center,
                'r' => TextAlign.right,
                _ => TextAlign.left,
              },
              style: TextStyle(
                color: Colors.black,
                fontSize: l.points * point,
                height: 1.2,
                fontWeight: l.bold ? FontWeight.w700 : null,
              ),
            ),
        ],
      ),
    ),
  );
}
