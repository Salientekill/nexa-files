import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/file_kinds.dart';
import '../core/fs.dart';
import 'analysis/cleaner_page.dart';
import 'analysis/items_page.dart';
import 'browser/entry_actions.dart';
import 'home/hub_tools.dart' show primaryRoot;
import 'incoming_flows.dart';
import 'network/nearby_page.dart';
import 'shell.dart';
import 'tools/downloader_page.dart' show downloadDir;

const shortcutPrefix = 'nexa-open:'; // igual a IncomingBridge.SHORTCUT_PREFIX
const viewPrefix = 'nexa-view:'; // igual a IncomingBridge.VIEW_PREFIX (file:// de outro app)
const targetPrefix = 'nexa-target:'; // igual a IncomingBridge.TARGET_PREFIX (atalhos estáticos do launcher)

/// Entradas de outros apps (ver IncomingBridge.kt): "Abrir com Nexa" (VIEW), "Salvar no Nexa" (SEND),
/// seletor de arquivos (GET_CONTENT) e atalhos da tela inicial.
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
    incomingChannel.setMethodCallHandler((call) async {
      if (call.method == 'incoming') _dispatch(call.arguments);
    });
    incomingChannel.invokeMethod<Object>('takeInitial').then(_dispatch);
  }

  Future<void> _dispatch(Object? msg) async {
    if (!mounted || msg == null) return;
    if (msg is String) {
      if (msg.startsWith(shortcutPrefix)) return _openShortcut(msg.substring(shortcutPrefix.length));
      if (msg.startsWith(viewPrefix)) return _openShortcut(msg.substring(viewPrefix.length), view: true);
      if (msg.startsWith(targetPrefix)) return _openTarget(msg.substring(targetPrefix.length));
      return;
    }
    final m = msg as Map;
    final items = incomingItems(m['items']);
    switch (m['kind']) {
      case 'view':
        if (items.isEmpty) return;
        final paths = await fetchIncoming(context, items);
        if (paths != null && paths.isNotEmpty && mounted) await openReceived(context, paths.first, fromCache: true);
      case 'share':
        await showShareSheet(context, items, m['text'] as String?, m['subject'] as String?);
      case 'pick':
        await pickForOtherApp(
          context,
          List<String>.from(m['mimes'] as List? ?? const ['*/*']),
          multiple: m['multiple'] == true,
        );
    }
  }

  /// Atalho do ícone (res/xml/shortcuts.xml) ou do widget (StorageWidget.kt). Valor desconhecido é ignorado.
  void _openTarget(String target) {
    Widget? page;
    switch (target) {
      case 'analysis':
        Nav.instance.value = Nav.analysis;
      case 'clean':
        page = CleanerPage(root: primaryRoot());
      case 'downloads':
        Nav.instance.openFolder(downloadDir());
      case 'send':
        page = const NearbyPage();
      case 'search':
        page = ItemsPage.search(primaryRoot());
      case 'photos':
        page = ItemsPage.kind(primaryRoot(), FileKind.image);
      default:
        return;
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
    if (page != null) Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page!));
  }

  /// Atalho da tela inicial. Só caminhos dentro dos volumes: qualquer app pode mandar esse intent,
  /// e ele não pode servir para abrir arquivos internos do Nexa.
  /// [view]: arquivo aberto por outro app via file:// (APK vai para a estação).
  Future<void> _openShortcut(String path, {bool view = false}) async {
    final app = AppState.instance;
    if (path.split('/').contains('..') || !app.volumes.any((v) => isWithin(v.path, path))) return;
    final entry = await statEntry(path);
    if (entry == null || !mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    if (entry.isDir) {
      Nav.instance.openFolder(path);
    } else if (view) {
      await openReceived(context, path, fromCache: false);
    } else {
      await openEntry(context, entry);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
