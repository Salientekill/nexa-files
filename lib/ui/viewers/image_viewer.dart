import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../editors/image_editor_page.dart';

/// Galeria em tela cheia: deslize entre as imagens da pasta, pinça para zoom, toque para esconder a barra.
class ImageViewer extends StatefulWidget {
  const ImageViewer({super.key, required this.paths, required this.initial});
  final List<String> paths;
  final String initial;

  @override
  State<ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<ImageViewer> {
  late final PageController _pages;
  late int _index;
  bool _chrome = true;

  @override
  void initState() {
    super.initState();
    _index = widget.paths.indexOf(widget.initial).clamp(0, widget.paths.length - 1);
    _pages = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.paths[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: _chrome
          ? AppBar(
              backgroundColor: Colors.black54,
              foregroundColor: Colors.white,
              title: Text(baseName(path), style: const TextStyle(color: Colors.white, fontSize: 16)),
              actions: [
                Center(
                  child: Text('${_index + 1}/${widget.paths.length}', style: const TextStyle(color: Colors.white70)),
                ),
                if (editableImageExts.contains(extensionOf(path)))
                  IconButton(
                    tooltip: 'Editar',
                    icon: const Icon(Icons.edit_rounded),
                    onPressed: () => editImageFlow(context, path),
                  ),
                IconButton(
                  tooltip: 'Compartilhar',
                  icon: const Icon(Icons.share_rounded),
                  onPressed: () => SharePlus.instance.share(ShareParams(files: [XFile(path)])),
                ),
              ],
            )
          : null,
      body: GestureDetector(
        onTap: () => setState(() => _chrome = !_chrome),
        child: PageView.builder(
          controller: _pages,
          itemCount: widget.paths.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (context, i) => InteractiveViewer(
            maxScale: 8,
            child: Center(
              child: Image.file(
                File(widget.paths[i]),
                fit: BoxFit.contain,
                // Limita a decodificação à resolução da tela (fotos enormes não estouram a memória).
                cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context) * 2).round(),
                errorBuilder: (_, _, _) => const Icon(Icons.broken_image_rounded, color: Colors.white54, size: 64),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
