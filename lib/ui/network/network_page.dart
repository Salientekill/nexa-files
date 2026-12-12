import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../network/remote_fs.dart';
import '../../network/server_passwords.dart';
import '../browser/browser_controller.dart';
import '../widgets/common.dart';
import 'auto_backup_page.dart';
import 'ftp_server_page.dart';
import 'lan_scan_page.dart';
import 'nearby_page.dart';
import 'remote_browser_page.dart';
import 'wifi_share_page.dart';

class NetworkPage extends StatelessWidget {
  const NetworkPage({super.key});

  Future<void> _connect(BuildContext context, RemoteServer server) async {
    final saved = await ServerPasswords.read(server);
    if (!context.mounted) return;
    final password =
        saved ??
        await promptText(
          context,
          server.kind == RemoteKind.s3
              ? 'Chave secreta'
              : 'Senha de ${server.user.isEmpty ? 'acesso' : server.user}',
          label: server.kind == RemoteKind.s3 ? 'Secret Access Key' : 'Senha (deixe vazio se não houver)',
          obscure: true,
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
      final fs = await RemoteFs.connect(server, password, checkHostKey: (fp) => _checkHostKey(context, server, fp));
      if (saved == null) await ServerPasswords.save(server, password);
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
      if (saved != null) {
        // A senha salva pode ter mudado no servidor: esquece e pede de novo na próxima tentativa.
        await ServerPasswords.forget(server);
        if (!context.mounted) return;
      }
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
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_upload_rounded),
                title: const Text('Backup automático'),
                subtitle: const Text('Envia sozinho fotos e pastas para um servidor seu.'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AutoBackupPage())),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.send_to_mobile_rounded),
                title: const Text('Enviar para aparelho'),
                subtitle: const Text('Celular ↔ celular ou celular ↔ PC com o Nexa, na mesma rede Wi-Fi.'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NearbyPage())),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.dns_rounded),
                title: const Text('Servidor FTP'),
                subtitle: const Text('Abra a pasta no Explorador do Windows ou no FileZilla.'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => FtpServerPage(root: BrowserController.instance.tab.path))),
              ),
            ),
            const SectionHeader('Servidores'),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LanScanPage())),
                icon: const Icon(Icons.radar_rounded),
                label: const Text('Procurar na rede (PCs, NAS, servidores)'),
              ),
            ),
            if (app.servers.isEmpty)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.dns_rounded),
                  title: Text('Nenhum servidor salvo'),
                  subtitle: Text('Adicione um servidor SFTP, WebDAV (Nextcloud), SMB ou FTP.'),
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
                          child: Icon(switch (s.kind) {
                            RemoteKind.sftp => Icons.terminal_rounded,
                            RemoteKind.smb => Icons.computer_rounded,
                            RemoteKind.webdav => Icons.cloud_rounded,
                            RemoteKind.ftp => Icons.dns_rounded,
                            RemoteKind.s3 => Icons.inventory_2_rounded,
                          }, color: scheme.onSecondaryContainer),
                        ),
                        title: Text(s.title),
                        subtitle: Text('${s.kind.label} • ${s.host}${s.user.isEmpty ? '' : ' • ${s.user}'}'),
                        onTap: () => _connect(context, s),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) async {
                            switch (v) {
                              case 'edit':
                                editServer(context, existing: s);
                              case 'forget':
                                await ServerPasswords.forget(s);
                                if (context.mounted) showSnack(context, 'Senha esquecida');
                              default:
                                await ServerPasswords.forget(s);
                                app.removeServer(s);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Editar')),
                            PopupMenuItem(value: 'forget', child: Text('Esquecer senha')),
                            PopupMenuItem(value: 'delete', child: Text('Remover')),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Text(
              'SMB é experimental (biblioteca em versão inicial). A senha fica no cofre criptografado do sistema '
              'depois da primeira conexão; use "Esquecer senha" para apagá-la.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Primeira conexão SSH: mostra a impressão digital e pergunta. Se mudar depois, recusa
/// (pode ser outro computador se passando pelo servidor) — como o OpenSSH faz.
Future<bool> _checkHostKey(BuildContext context, RemoteServer server, String fingerprint) async {
  final app = AppState.instance;
  final key = '${server.host}:${server.port ?? server.kind.defaultPort}';
  final known = app.knownHosts[key];
  if (known == fingerprint) return true;
  if (!context.mounted) return false;
  if (known != null) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.gpp_bad_rounded, color: Theme.of(ctx).colorScheme.error),
        title: const Text('A identidade do servidor mudou'),
        content: Text(
          'A conexão foi bloqueada. Isso acontece quando o servidor é reinstalado, mas também pode '
          'ser alguém se passando por ele.\n\nEsperado: $known\nRecebido: $fingerprint\n\n'
          'Se a mudança for legítima, remova e adicione o servidor de novo.',
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendi'))],
      ),
    );
    return false;
  }
  final trust = await confirm(
    context,
    'Primeira conexão com ${server.host}',
    'Confira se a impressão digital abaixo é a do seu servidor:\n\n$fingerprint',
    ok: 'Confiar e conectar',
  );
  if (trust) app.trustHost(key, fingerprint);
  return trust;
}

/// Endereços prontos dos serviços mais comuns (o usuário só completa conta/bucket).
const _presets = <RemoteKind, List<(String, String)>>{
  RemoteKind.webdav: [
    ('Yandex Disk', 'https://webdav.yandex.com'),
    ('pCloud', 'https://webdav.pcloud.com'),
    ('Koofr', 'https://app.koofr.net/dav/Koofr'),
    ('Nextcloud', 'https://SEU-SERVIDOR/remote.php/dav/files/USUARIO/'),
    ('4shared', 'https://webdav.4shared.com'),
  ],
  RemoteKind.s3: [
    ('Amazon S3', 's3.us-east-1.amazonaws.com'),
    ('Cloudflare R2', 'https://ID-DA-CONTA.r2.cloudflarestorage.com/BUCKET'),
    ('Backblaze B2', 's3.us-west-004.backblazeb2.com'),
    ('Wasabi', 's3.us-east-1.wasabisys.com'),
  ],
};

/// [draft] preenche um servidor novo (ex.: achado em "Procurar na rede").
Future<void> editServer(BuildContext context, {RemoteServer? existing, RemoteServer? draft}) async {
  final start = existing ?? draft;
  var kind = start?.kind ?? RemoteKind.sftp;
  final host = TextEditingController(text: start?.host);
  final port = TextEditingController(text: start?.port?.toString() ?? '');
  final user = TextEditingController(text: start?.user);
  final label = TextEditingController(text: start?.label);
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(existing == null ? 'Novo servidor' : 'Editar servidor'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in RemoteKind.values)
                    ChoiceChip(label: Text(k.label), selected: kind == k, onSelected: (_) => setState(() => kind = k)),
                ],
              ),
              const SizedBox(height: 8),
              Text(switch (kind) {
                RemoteKind.sftp => 'Servidores Linux, Raspberry Pi, NAS e VPS (SSH). Criptografado.',
                RemoteKind.webdav => 'Nextcloud, ownCloud, NAS e serviços com WebDAV. Use https.',
                RemoteKind.smb => 'Pastas compartilhadas do Windows (experimental).',
                RemoteKind.ftp => 'FTP comum. Atenção: senha e arquivos trafegam sem criptografia.',
                RemoteKind.s3 => 'Amazon S3, Cloudflare R2, Backblaze B2, Wasabi ou MinIO. Usuário = chave de acesso.',
              }, style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
              if (_presets[kind] case final presets?) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (name, url) in presets)
                      ActionChip(
                        label: Text(name),
                        onPressed: () {
                          host.text = url;
                          if (label.text.isEmpty) label.text = name;
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: host,
                keyboardType: kind == RemoteKind.webdav || kind == RemoteKind.s3
                    ? TextInputType.url
                    : TextInputType.text,
                decoration: InputDecoration(
                  labelText: switch (kind) {
                    RemoteKind.webdav => 'Endereço WebDAV (ex.: https://nuvem.com/remote.php/dav/files/usuario/)',
                    RemoteKind.s3 => 'Endereço (ex.: s3.sa-east-1.amazonaws.com ou …/meu-bucket)',
                    _ => 'Endereço (ex.: 192.168.0.10)',
                  },
                ),
              ),
              const SizedBox(height: 12),
              if (kind == RemoteKind.sftp || kind == RemoteKind.ftp) ...[
                TextField(
                  controller: port,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: 'Porta (padrão ${kind.defaultPort})'),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: user,
                decoration: InputDecoration(
                  labelText: kind == RemoteKind.s3 ? 'Chave de acesso (Access Key ID)' : 'Usuário',
                ),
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
