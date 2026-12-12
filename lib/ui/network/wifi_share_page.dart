import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/app_state.dart' show AppState;
import '../../core/notifications.dart';
import '../../network/wifi_server.dart';
import '../widgets/common.dart';

/// Liga um servidor na rede local: o PC abre o endereço no navegador e baixa/envia arquivos.
class WifiSharePage extends StatefulWidget {
  const WifiSharePage({super.key, required this.root});
  final String root;

  @override
  State<WifiSharePage> createState() => _WifiSharePageState();
}

class _WifiSharePageState extends State<WifiSharePage> {
  late final WifiServer _server = WifiServer(widget.root);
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
      title: 'Compartilhamento por Wi-Fi ligado',
      text: _server.url ?? '',
      ongoing: true,
      server: true,
      action: 'Parar',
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
    try {
      await _server.start();
      // Saiu da tela enquanto ligava: o dispose já rodou, então desliga aqui (senão o servidor fica aberto).
      if (!mounted) return await _server.stop();
      if (_server.address == null) {
        await _server.stop();
        _error = 'Conecte-se a uma rede Wi-Fi para compartilhar.';
      }
    } on Object catch (e) {
      _error = 'Não foi possível iniciar: $e';
    }
    _syncNotice();
    if (mounted) setState(() => _starting = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = _server.url;
    return Scaffold(
      appBar: AppBar(title: const Text('Transferir por Wi-Fi')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  if (url == null) ...[
                    Icon(Icons.wifi_tethering_rounded, size: 72, color: scheme.primary),
                    const SizedBox(height: 16),
                    Text(
                      'Compartilhe "${AppState.instance.displayName(widget.root)}" com qualquer computador ou celular na mesma rede.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                      child: QrImageView(data: url, size: 200),
                    ),
                    const SizedBox(height: 20),
                    Text('Abra no navegador do outro aparelho:', style: TextStyle(color: scheme.onSurfaceVariant)),
                    const SizedBox(height: 6),
                    SelectableText(
                      url,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: url));
                        showSnack(context, 'Endereço copiado');
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copiar endereço'),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(color: scheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _starting ? null : _toggle,
                      style: url != null ? FilledButton.styleFrom(backgroundColor: scheme.error) : null,
                      icon: Icon(url != null ? Icons.stop_rounded : Icons.play_arrow_rounded),
                      label: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(url != null ? 'Parar compartilhamento' : 'Iniciar compartilhamento'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.shield_rounded),
            title: const Text('Privado por padrão'),
            subtitle: const Text(
              'O endereço tem um código aleatório novo a cada início, só funciona na sua rede '
              'e o servidor desliga ao sair desta tela.',
            ),
            tileColor: scheme.surfaceContainerLow,
          ),
        ],
      ),
    );
  }
}
