import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../network/remote_fs.dart';
import '../browser/browser_controller.dart';
import '../widgets/common.dart';
import 'remote_browser_page.dart';
import 'wifi_share_page.dart';

class NetworkPage extends StatelessWidget {
  const NetworkPage({super.key});

  Future<void> _connect(BuildContext context, RemoteServer server) async {
    final password = await promptText(
      context,
      'Senha de ${server.user.isEmpty ? 'acesso' : server.user}',
      label: 'Senha (deixe vazio se não houver)',
      ok: 'Conectar',
    );
    if (password == null || !context.mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(children: [CircularProgressIndicator(), SizedBox(width: 20), Text('Conectando…')]),
      ),
    );
    try {
      final fs = await RemoteFs.connect(server, password);
      if (!context.mounted) return;
      Navigator.pop(context);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RemoteBrowserPage(server: server, fs: fs),
        ),
      );
    } on Object catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Falha ao conectar: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Rede')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => editServer(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Adicionar servidor'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
          children: [
            Card(
              color: scheme.tertiaryContainer,
              child: InkWell(
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => WifiSharePage(root: BrowserController.instance.tab.path))),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Icon(Icons.wifi_rounded, size: 40, color: scheme.onTertiaryContainer),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Transferir por Wi-Fi',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                                color: scheme.onTertiaryContainer,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Acesse a pasta aberta em Arquivos pelo navegador do PC, sem cabo.',
                              style: TextStyle(color: scheme.onTertiaryContainer),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: scheme.onTertiaryContainer),
                    ],
                  ),
                ),
              ),
            ),
            const SectionHeader('Servidores'),
            if (app.servers.isEmpty)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.dns_rounded),
                  title: Text('Nenhum servidor salvo'),
                  subtitle: Text('Adicione uma pasta compartilhada do Windows (SMB) ou um servidor FTP.'),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (final s in app.servers)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: scheme.secondaryContainer,
                          child: Icon(
                            s.kind == RemoteKind.smb ? Icons.computer_rounded : Icons.cloud_rounded,
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                        title: Text(s.title),
                        subtitle: Text(
                          '${s.kind.name.toUpperCase()} • ${s.host}${s.user.isEmpty ? '' : ' • ${s.user}'}',
                        ),
                        onTap: () => _connect(context, s),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) => v == 'edit' ? editServer(context, existing: s) : app.removeServer(s),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Editar')),
                            PopupMenuItem(value: 'delete', child: Text('Remover')),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Text(
              'SMB é experimental (biblioteca em versão inicial). Senhas nunca são salvas: são pedidas a cada conexão.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> editServer(BuildContext context, {RemoteServer? existing}) async {
  var kind = existing?.kind ?? RemoteKind.smb;
  final host = TextEditingController(text: existing?.host);
  final port = TextEditingController(text: existing?.port?.toString() ?? '');
  final user = TextEditingController(text: existing?.user);
  final label = TextEditingController(text: existing?.label);
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(existing == null ? 'Novo servidor' : 'Editar servidor'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<RemoteKind>(
                segments: const [
                  ButtonSegment(
                    value: RemoteKind.smb,
                    label: Text('SMB (Windows)'),
                    icon: Icon(Icons.computer_rounded),
                  ),
                  ButtonSegment(value: RemoteKind.ftp, label: Text('FTP'), icon: Icon(Icons.cloud_rounded)),
                ],
                selected: {kind},
                onSelectionChanged: (s) => setState(() => kind = s.first),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: host,
                decoration: const InputDecoration(labelText: 'Endereço (ex.: 192.168.0.10)'),
              ),
              const SizedBox(height: 12),
              if (kind == RemoteKind.ftp) ...[
                TextField(
                  controller: port,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Porta (padrão 21)'),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: user,
                decoration: const InputDecoration(labelText: 'Usuário'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: label,
                decoration: const InputDecoration(labelText: 'Apelido (opcional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    ),
  );
  final h = host.text.trim();
  if (saved != true || h.isEmpty) return;
  final p = int.tryParse(port.text.trim());
  AppState.instance.saveServer(
    RemoteServer(
      kind: kind,
      host: h,
      port: p != null && p > 0 && p < 65536 ? p : null,
      user: user.text.trim(),
      label: label.text.trim(),
    ),
    replacing: existing,
  );
}
