import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/file_kinds.dart';
import '../core/fs.dart';
import '../l10n/l10n.dart';
import 'analysis/cleaner_page.dart';
import 'analysis/items_page.dart';
import 'app_lock.dart';
import 'browser/entry_actions.dart';
import 'home/hub_tools.dart' show primaryRoot;
import 'incoming_flows.dart';
import 'network/ftp_server_page.dart';
import 'network/nearby_page.dart';
import 'photos/memory_page.dart';
import 'recorder/recorder_page.dart';
import 'scan/scan_flow.dart';
import 'shell.dart';
import 'tools/downloader_page.dart' show downloadDir;
import 'widgets/common.dart';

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
  int _asked = 0;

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
      case 'refused':
        showSnack(context, context.l10n.uiOpenRefused);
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

  /// Atalho do ícone (res/xml/shortcuts.xml), do widget (StorageWidget.kt) ou do painel rápido (QuickTiles.kt). Valor
  /// desconhecido é ignorado.
  Future<void> _openTarget(String target) async {
    // Servidor e câmera não podem começar atrás da tela de bloqueio do Nexa.
    if (target == 'pc' || target == 'scan') {
      final ask = ++_asked;
      await AppLock.whenOpen();
      if (!mounted || ask != _asked) return; // tocou de novo enquanto esperava: vale o último
    }
    if (target == 'pc' && FtpServerPage.running) return; // já ligado e na tela
    if (target == 'scan' && scanOpen) return; // continua o documento que está aberto
    Widget? page;
    switch (target) {
      case 'analysis':
        Nav.instance.value = Nav.analysis;
      case 'clean':
        page = CleanerPage(root: primaryRoot());
      case 'downloads':
        Nav.instance.openFolder(downloadDir());
      case 'pc':
        page = FtpServerPage(root: primaryRoot(), start: true);
      case 'scan':
        Navigator.of(context).popUntil((r) => r.isFirst);
        return scanFlow(context);
      case 'send':
        page = const NearbyPage();
      case 'search':
        page = ItemsPage.search(primaryRoot());
      case 'recorder':
        if (recorderOpen) return;
        page = const RecorderPage();
      case 'day':
        page = MemoryPage(root: primaryRoot());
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
