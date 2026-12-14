import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';

/// Imagens de um servidor, sem baixar para o aparelho. [urlOf] dá o endereço de cada uma quando ela aparece.
class RemoteImagePage extends StatefulWidget {
  const RemoteImagePage({super.key, required this.names, required this.initial, required this.urlOf});
  final List<String> names;
  final int initial;
  final Future<String> Function(int index) urlOf;

  @override
  State<RemoteImagePage> createState() => _RemoteImagePageState();
}

class _RemoteImagePageState extends State<RemoteImagePage> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;
  final _urls = <int, Future<String>>{};
  bool _zoomed = false; // com zoom, arrastar move a imagem em vez de trocar

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(widget.names[_index], maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
    body: PageView.builder(
      controller: _pages,
      physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
      itemCount: widget.names.length,
      onPageChanged: (i) => setState(() {
        _index = i;
        _zoomed = false;
      }),
      itemBuilder: (_, i) => FutureBuilder(
        future: _urls[i] ??= widget.urlOf(i),
        builder: (context, url) => url.hasError
            ? _failed(context)
            : !url.hasData
            ? const Center(child: CircularProgressIndicator())
            : _Zoomable(
                onZoom: (z) => z == _zoomed ? null : setState(() => _zoomed = z),
                child: Image.network(
                  url.data!,
                  semanticLabel: widget.names[i],
                  // Foto de 50 MP inteira na memória derrubaria o app; o dobro da tela basta para o zoom.
                  cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context) * 2).round(),
                  loadingBuilder: (_, child, p) => p == null
                      ? child
                      : Center(
                          child: CircularProgressIndicator(
                            value: p.expectedTotalBytes == null
                                ? null
                                : p.cumulativeBytesLoaded / p.expectedTotalBytes!,
                          ),
                        ),
                  errorBuilder: (context, _, _) => _failed(context),
                ),
              ),
      ),
    ),
  );

  Widget _failed(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        context.l10n.netStreamImageError,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white),
      ),
    ),
  );
}

class _Zoomable extends StatefulWidget {
  const _Zoomable({required this.child, required this.onZoom});
  final Widget child;
  final ValueChanged<bool> onZoom;

  @override
  State<_Zoomable> createState() => _ZoomableState();
}

class _ZoomableState extends State<_Zoomable> {
  final _view = TransformationController();

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    transformationController: _view,
    maxScale: 8,
    onInteractionEnd: (_) => widget.onZoom(_view.value.getMaxScaleOnAxis() > 1.01),
    child: Center(child: widget.child),
  );
}
