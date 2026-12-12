import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/archive_ops.dart' show isArchivePath;
import '../core/fs.dart';
import 'browser/browser_controller.dart';
import 'browser/entry_actions.dart';
import 'shell.dart';
import 'viewers/text_editor.dart';
import 'viewers/zip_viewer.dart';

const _channel = MethodChannel('nexa/intent');
const shortcutPrefix = 'nexa-open:'; // igual a IncomingBridge.SHORTCUT_PREFIX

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
    if (path.startsWith(shortcutPrefix)) {
      _openShortcut(path.substring(shortcutPrefix.length));
      return;
    }
    final downloads = joinPath(app.volumes.isNotEmpty ? app.volumes.first.path : app.home, 'Download');
    final page = isArchivePath(path)
        ? ZipViewer(path: path, extractTo: downloads)
        : TextEditor(path: path, copyTo: downloads);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  /// Atalho da tela inicial. Só caminhos dentro dos volumes: qualquer app pode mandar esse intent,
  /// e ele não pode servir para abrir arquivos internos do Nexa.
  Future<void> _openShortcut(String path) async {
    final app = AppState.instance;
    if (path.split('/').contains('..') || !app.volumes.any((v) => isWithin(v.path, path))) return;
    final entry = await statEntry(path);
    if (entry == null || !mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    if (entry.isDir) {
      Nav.instance.value = Nav.files;
      BrowserController.instance.open(path);
    } else {
      openEntry(context, entry);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
