import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/app_state.dart' show AppState;
import '../../core/notifications.dart';
import '../../l10n/l10n.dart';
import '../../network/wifi_server.dart';
import '../home/hub_tools.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import 'share_panel.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// Liga um servidor na rede local: o PC abre o endereço no navegador e baixa/envia arquivos.
class WifiSharePage extends StatefulWidget {
  const WifiSharePage({super.key, required this.root, this.shareApp = false});
  final String root;

  /// "Compartilhar o Nexa": serve o APK instalado para quem ainda não tem o app (só Android).
  final bool shareApp;

  @override
  State<WifiSharePage> createState() => _WifiSharePageState();
}

class _WifiSharePageState extends State<WifiSharePage> {
  late String _root = widget.root;
  late WifiServer _server = WifiServer(_root);
  bool _starting = false;
  String? _error;

  @override
  void dispose() {
    _server.stop(); // nunca deixa o servidor ligado depois de sair da tela
    Notifications.cancel(_noticeId);
    super.dispose();
  }

  final int _noticeId = Notifications.newId();

  /// Notificação fixa enquanto o servidor estiver ligado, com "Parar".
  void _syncNotice() {
    if (!_server.running) return unawaited(Notifications.cancel(_noticeId));
    Notifications.askOnce();
    Notifications.show(
      _noticeId,
      title: widget.shareApp ? currentL10n.netWifiNoticeApp : currentL10n.netWifiNotice,
      // Só IP:porta: o token do link é a única senha (e dá permissão de envio), e a notificação aparece na tela
      // de bloqueio e para apps com acesso às notificações. O link completo fica na tela do app.
      text: Uri.tryParse(_server.url ?? '')?.authority ?? '',
      ongoing: true,
      server: true,
      action: currentL10n.netStop,
      onAction: () {
        if (_server.running) _toggle();
      },
    );
  }

  Future<void> _toggle() async {
    if (_server.running) {
      await _server.stop();
      _syncNotice();
      if (mounted) setState(() {});
      return;
    }
    setState(() {
      _starting = true;
      _error = null;
    });
    final l10n = context.l10n;
    try {
      if (widget.shareApp && _server.apk == null) {
        // ApplicationInfo.sourceDir (ver AppsBridge.kt): o base.apk do app instalado.
        final apk = await const MethodChannel('nexa/apps').invokeMethod<String>('ownApk');
        if (apk == null) throw FileSystemException(l10n.netApkNotFound);
        _server = WifiServer('', apk: apk);
      }
      await _server.start();
      // Saiu da tela enquanto ligava: o dispose já rodou, então desliga aqui (senão o servidor fica aberto).
      if (!mounted) return await _server.stop();
      if (_server.address == null) {
        await _server.stop();
        _error = l10n.netWifiNeeded;
      }
    } on Object catch (e) {
      _error = l10n.netCouldNotStart(describeError(e));
    }
    _syncNotice();
    if (mounted) setState(() => _starting = false);
  }

  /// Só com o servidor parado: a pasta é fixada no início.
  Future<void> _pickRoot() async {
    final l10n = context.l10n;
    final dir = await pickFolder(context, title: l10n.netSharedFolder, start: _root, ok: l10n.netUseThisFolder);
    if (dir == null || !mounted || _server.running) return;
    setState(() {
      _root = dir;
      _server = WifiServer(dir);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = _server.url;
    return Scaffold(
      appBar: AppBar(title: Text(widget.shareApp ? context.l10n.netShareNexa : context.l10n.netWifiTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SharePanel(
            icon: widget.shareApp ? Icons.install_mobile_rounded : Icons.language_rounded,
            color: toolColor('pc'),
            intro: widget.shareApp
                ? context.l10n.netWifiIntroApp
                : context.l10n.netWifiIntro(AppState.instance.displayName(_root)),
            details: url == null
                ? null
                : [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                      child: QrImageView(data: url, size: 200),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      widget.shareApp ? context.l10n.netWifiScanQr : context.l10n.netWifiOpenBrowser,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      url,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: url));
                        showSnack(context, context.l10n.netAddressCopied);
                      },
                      icon: const LineIcon(Icons.copy_rounded),
                      label: Text(context.l10n.netCopyAddress),
                    ),
                  ],
            startLabel: context.l10n.netStartSharing,
            stopLabel: context.l10n.netStopSharing,
            onToggle: _starting ? null : _toggle,
            error: _error,
          ),
          if (!widget.shareApp) ...[
            const SizedBox(height: 10),
            SharedFolderTile(path: _root, onChange: url == null && !_starting ? _pickRoot : null),
          ],
          const SizedBox(height: 8),
          ListTile(
            leading: const LineIcon(Icons.shield_rounded),
            title: Text(context.l10n.netPrivate),
            subtitle: Text(context.l10n.netPrivateHint),
            tileColor: scheme.surfaceContainerLow,
          ),
        ],
      ),
    );
  }
}
