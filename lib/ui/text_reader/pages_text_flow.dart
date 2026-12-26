import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/photo_text.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import 'reader_common.dart';
import 'text_result_page.dart';

/// Lê todas as páginas de um documento escaneado e abre o texto delas, uma depois da outra.
Future<void> pagesTextFlow(
  BuildContext context,
  Future<List<Uint8List>> Function() pages, {
  required String name,
  String? dir,
}) async {
  if (!await askTextReader(context) || !context.mounted) return;
  final text = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ReadingDialog(pages),
  );
  if (text == null || !context.mounted) return;
  if (text.isEmpty) return showSnack(context, context.l10n.readerNothing);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TextResultPage(text: text, name: name, title: name, dir: dir),
    ),
  );
}

class _ReadingDialog extends StatefulWidget {
  const _ReadingDialog(this.pages);
  final Future<List<Uint8List>> Function() pages;

  @override
  State<_ReadingDialog> createState() => _ReadingDialogState();
}

class _ReadingDialogState extends State<_ReadingDialog> {
  bool _gone = false, _downloading = false;
  double? _progress;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }

  void _step(double? p, {bool downloading = false}) {
    if (mounted) {
      setState(() {
        _progress = p;
        _downloading = downloading;
      });
    }
  }

  Future<void> _run() async {
    final reader = TextReader.instance;
    TextEngine? engine;
    try {
      if (await reader.missing() > 0) {
        await reader.download(onProgress: (p) => _step(p, downloading: true), cancelled: () => _gone);
      }
      _step(null);
      final pages = await widget.pages();
      if (_gone) return;
      engine = await reader.open();
      final out = <String>[];
      for (final (i, jpeg) in pages.indexed) {
        final codec = await ui.instantiateImageCodec(jpeg);
        final photo = (await codec.getNextFrame()).image;
        codec.dispose();
        try {
          final lines = await readPhotoText(
            photo,
            engine,
            onProgress: (p) => _step((i + p) / pages.length),
            cancelled: () => _gone,
          );
          if (_gone) return;
          if (lines.isNotEmpty) out.add(joinLines(lines));
        } finally {
          photo.dispose();
        }
      }
      if (mounted) Navigator.pop(context, out.join('\n\n'));
    } on Object catch (e) {
      debugPrint('Texto das páginas: $e');
      if (!mounted) return;
      showSnack(context, context.l10n.photoAiFailed);
      Navigator.pop(context);
    } finally {
      await engine?.close();
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_downloading ? context.l10n.photoAiDownloading : context.l10n.readerReading),
    content: LinearProgressIndicator(value: _progress),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel))],
  );
}
