import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/archive_ops.dart' show isArchivePath;
import '../core/fs.dart';
import 'viewers/text_editor.dart';
import 'viewers/zip_viewer.dart';

const _channel = MethodChannel('nexa/intent');

/// "Abrir com Nexa Files": recebe o arquivo copiado pelo lado nativo (ver IncomingBridge.kt)
/// e abre o visualizador. Resultados (extração, cópia) vão para Downloads, não para o cache.
class IncomingHandler extends StatefulWidget {
  const IncomingHandler({super.key, required this.child});
  final Widget child;

  @override
  State<IncomingHandler> createState() => _IncomingHandlerState();
}

class _IncomingHandlerState extends State<IncomingHandler> {
  @override
  void initState() {
    super.initState();
    if (!Platform.isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'incoming') _open(call.arguments as String);
    });
    _channel.invokeMethod<String>('takeInitial').then((path) {
      if (path != null) _open(path);
    });
  }

  void _open(String path) {
    if (!mounted) return;
    final app = AppState.instance;
    final downloads = joinPath(app.volumes.isNotEmpty ? app.volumes.first.path : app.home, 'Download');
    final page = isArchivePath(path)
        ? ZipViewer(path: path, extractTo: downloads)
        : TextEditor(path: path, copyTo: downloads);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
