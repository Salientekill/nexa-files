import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart' show AppState, configuredDir;
import '../../core/notifications.dart';
import '../../network/ftp_server.dart';
import '../../network/server_passwords.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';

/// Liga um servidor FTP: o PC abre "ftp://..." no Explorador de Arquivos ou no FileZilla.
class FtpServerPage extends StatefulWidget {
  const FtpServerPage({super.key, required this.root});
  final String root; // usada quando nenhuma pasta foi escolhida (ou a escolhida sumiu)

  @override
  State<FtpServerPage> createState() => _FtpServerPageState();
}

class _FtpServerPageState extends State<FtpServerPage> {
  FtpServer? _ftp;
  FtpServer get _server => _ftp ??= FtpServer(_root);
  String get _root => configuredDir(AppState.instance.settings.ftpRoot, widget.root);
  bool _starting = false;
  String? _error;

  @override
  void dispose() {
    _ftp?.stop(); // nunca deixa o servidor ligado depois de sair da tela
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
      title: 'Servidor FTP ligado',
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
    final port = AppState.instance.settings.ftpPort;
    try {
      // A senha fixa (se houver) é lida a cada início: mudá-la nas Configurações vale na próxima vez.
      _ftp = FtpServer(_root, password: await ServerPasswords.readFtp());
      await _server.start(port: port == 0 ? null : port);
      // Saiu da tela enquanto ligava: o dispose já rodou, então desliga aqui (senão o servidor fica aberto).
      if (!mounted) return await _server.stop();
      if (_server.address == null) {
        await _server.stop();
        _error = 'Conecte-se a uma rede Wi-Fi para usar o FTP.';
      }
    } on SocketException catch (e) {
      _ftp = null;
      _error = port == 0
          ? 'Não foi possível iniciar: ${e.message}'
          : 'A porta $port está ocupada ou indisponível. Escolha outra em Configurações > Servidor FTP.';
    } on Object catch (e) {
      _ftp = null;
      _error = 'Não foi possível iniciar: $e';
    }
    _syncNotice();
    if (mounted) setState(() => _starting = false);
  }

  /// Só com o servidor parado: a pasta é fixada no início.
  Future<void> _pickRoot() async {
    final dir = await pickFolder(context, title: 'Pasta do servidor FTP', start: _root, ok: 'Usar esta pasta');
    if (dir == null || !mounted) return;
    final app = AppState.instance;
    app.updateSettings(app.settings.copyWith(ftpRoot: dir));
    setState(() => _ftp = null);
  }

  Widget _field(String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      title: Text(label, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
      subtitle: SelectableText(value, style: Theme.of(context).textTheme.titleMedium),
      trailing: IconButton(
        tooltip: 'Copiar',
        icon: const Icon(Icons.copy_rounded),
        onPressed: () {
          Clipboard.setData(ClipboardData(text: value));
          showSnack(context, '$label copiado');
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = _server.url;
    return Scaffold(
      appBar: AppBar(title: const Text('Servidor FTP')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
              child: Column(
                children: [
                  Icon(url == null ? Icons.dns_rounded : Icons.cloud_done_rounded, size: 64, color: scheme.primary),
                  const SizedBox(height: 12),
                  if (url == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Acesse "${AppState.instance.displayName(_root)}" pelo Explorador de Arquivos do Windows, '
                        'FileZilla ou outro cliente FTP na mesma rede.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    )
                  else ...[
                    _field('Endereço', url),
                    _field('Usuário', FtpServer.user),
                    _field('Senha', _server.password),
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
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _starting ? null : _toggle,
                        style: url != null ? FilledButton.styleFrom(backgroundColor: scheme.error) : null,
                        icon: Icon(url != null ? Icons.stop_rounded : Icons.play_arrow_rounded),
                        label: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(url != null ? 'Parar servidor' : 'Iniciar servidor'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.folder_rounded),
            title: const Text('Pasta compartilhada'),
            subtitle: Text(AppState.instance.displayName(_root)),
            trailing: TextButton(onPressed: url == null ? _pickRoot : null, child: const Text('Trocar')),
            tileColor: scheme.surfaceContainerLow,
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.warning_amber_rounded),
            title: const Text('Use só em rede confiável'),
            subtitle: const Text(
              'FTP não é criptografado. Sem senha fixa nas Configurações, a senha muda a cada início. '
              'O servidor desliga ao sair desta tela.',
            ),
            tileColor: scheme.surfaceContainerLow,
          ),
        ],
      ),
    );
  }
}
