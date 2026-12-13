import 'dart:io';

import 'package:dartssh2/dartssh2.dart' show SSHKeyPair;
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../../network/drive_fs.dart';
import '../../network/google_auth.dart';
import '../../network/remote_fs.dart';
import '../../network/server_passwords.dart';
import '../app_lock.dart';
import '../browser/browser_controller.dart';
import '../home/hub_tools.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import 'auto_backup_page.dart';
import 'device_link_gate.dart';
import 'ftp_server_page.dart';
import 'lan_scan_page.dart';
import 'nearby_page.dart';
import 'nearby_radar.dart';
import 'remote_browser_page.dart';
import 'transfer_history_page.dart';
import 'wifi_share_page.dart';

/// O aviso "aparelho sem bloqueio" aparece uma vez por execução do app, não a cada servidor.
bool _noLockWarned = false;

/// "Pedir desbloqueio para abrir servidores": false = a pessoa não se autenticou.
Future<bool> _unlockServers(BuildContext context) async {
  if (!AppState.instance.settings.lockServers) return true;
  final l10n = context.l10n;
  if (await deviceLockAvailable() == false) {
    if (!_noLockWarned && context.mounted) {
      _noLockWarned = true;
      showSnack(context, l10n.netNoScreenLock);
    }
    return true;
  }
  if (await authenticateDevice(l10n.netUnlockReason)) return true;
  if (context.mounted) showSnack(context, l10n.netUnlockCancelled);
  return false;
}

class NetworkPage extends StatelessWidget {
  const NetworkPage({super.key});

  Future<void> _connect(BuildContext context, RemoteServer server) async {
    if (!await _unlockServers(context) || !context.mounted) return;
    final saved = await ServerPasswords.read(server);
    if (!context.mounted) return;
    final password = saved ?? await _askCredential(context, server);
    if (password == null || !context.mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: Row(
          children: [const CircularProgressIndicator(), const SizedBox(width: 20), Text(ctx.l10n.netConnecting)],
        ),
      ),
    );
    try {
      final fs = await RemoteFs.connect(server, password, checkHostKey: (fp) => _checkHostKey(context, server, fp));
      if (saved == null) await ServerPasswords.save(server, password);
      if (!context.mounted) return;
      Navigator.pop(context);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RemoteBrowserPage(server: server, fs: fs, password: password),
        ),
      );
    } on Object catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context);
      // A senha salva pode ter mudado no servidor: esquece e pede de novo na próxima tentativa. No Drive
      // só quando o Google diz que o acesso acabou; queda de rede não pode custar um novo login.
      final stale = server.kind != RemoteKind.gdrive || (e is GoogleAuthException && e.revoked);
      if (saved != null && stale) {
        await ServerPasswords.forget(server);
        if (!context.mounted) return;
      }
      showSnack(context, context.l10n.netConnectFailed('$e'));
    }
  }

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final folder = BrowserController.instance.tab.path;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(context.l10n.netTitle)),
        body: LayoutBuilder(
          builder: (context, box) {
            const around = [_GuestBanner(), NearbyRadar()];
            final rest = [const SizedBox(height: 12), _Shortcuts(folder: folder), ..._servers(context)];
            const padding = EdgeInsets.fromLTRB(16, 0, 16, 32);
            if (box.maxWidth < 900) return ListView(padding: padding, children: [...around, ...rest]);
            return SingleChildScrollView(
              padding: padding,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(child: Column(children: around)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rest.sublist(1)),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _servers(BuildContext context) {
    final app = AppState.instance;
    final scheme = Theme.of(context).colorScheme;
    return [
      SectionHeader(
        context.l10n.netSectionServers,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: context.l10n.netScanTitle,
              onPressed: () => _push(context, const LanScanPage()),
              icon: const Icon(Icons.radar_rounded),
            ),
            TextButton.icon(
              onPressed: () => editServer(context),
              icon: const Icon(Icons.add_rounded),
              label: Text(context.l10n.netAddShort),
            ),
          ],
        ),
      ),
      if (app.servers.isEmpty)
        const _AddFirstServer()
      else
        Card(
          child: Column(
            children: [
              for (final s in app.servers)
                ListTile(
                  leading: IconBadge(_kindLook(s.kind).$1, _kindLook(s.kind).$2),
                  // Sem apelido, o título já é o endereço: o subtítulo não o repete.
                  title: Text(s.label.isNotEmpty ? s.label : s.host, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    [s.kind.label, if (s.label.isNotEmpty) s.host, if (s.user.isNotEmpty) s.user].join(' • '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _connect(context, s),
                  trailing: PopupMenuButton<String>(
                    tooltip: context.l10n.netServerOptions,
                    onSelected: (v) async {
                      switch (v) {
                        case 'edit':
                          editServer(context, existing: s);
                        case 'forget':
                          await ServerPasswords.forget(s);
                          if (context.mounted) showSnack(context, context.l10n.netPasswordForgotten);
                        default:
                          await ServerPasswords.forget(s);
                          await ServerPasswords.forgetKey(s);
                          app.removeServer(s);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'edit', child: Text(context.l10n.netEdit)),
                      PopupMenuItem(value: 'forget', child: Text(context.l10n.netForgetPassword)),
                      PopupMenuItem(value: 'delete', child: Text(context.l10n.remove)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
        child: Text(context.l10n.netPasswordNote, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
      ),
    ];
  }
}

/// Enquanto outro aparelho estiver com acesso: quem é e "Parar".
class _GuestBanner extends StatelessWidget {
  const _GuestBanner();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: linkGuest,
    builder: (context, guest, _) => guest == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.lock_open_rounded),
                title: Text(context.l10n.linkSharingWith(guest.name)),
                subtitle: guest.peer == null
                    ? Text(guest.host)
                    : Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          onPressed: () => connectToPeer(context, guest.peer!),
                          child: Text(context.l10n.linkSeeTheirs),
                        ),
                      ),
                trailing: FilledButton.tonal(onPressed: stopLinkSharing, child: Text(context.l10n.netStop)),
              ),
            ),
          ),
  );
}

/// Atalhos da rede, na mesma grade do Início.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.folder});
  final String folder;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    HubTool tool(String id, IconData icon, String label, Color color, Widget page) => HubTool(
      id,
      icon,
      label,
      color,
      ToolCategory.network,
      (c) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page)),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: GridView(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisExtent: 92),
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final t in [
              tool('send', Icons.upload_rounded, l10n.netSend, toolColor('send'), const NearbyPage(send: true)),
              tool('receive', Icons.download_rounded, l10n.netReceive, const Color(0xFF3D8BFF), const NearbyPage()),
              tool('pc', Icons.language_rounded, l10n.netInBrowser, toolColor('pc'), WifiSharePage(root: folder)),
              tool('ftp', Icons.dns_rounded, l10n.netFtpTitle, const Color(0xFF546E7A), FtpServerPage(root: folder)),
              tool(
                'backup',
                Icons.cloud_upload_rounded,
                l10n.netBackupShort,
                toolColor('backup'),
                const AutoBackupPage(),
              ),
              tool(
                'history',
                Icons.history_rounded,
                l10n.netHistory,
                const Color(0xFF8E7CF0),
                const TransferHistoryPage(),
              ),
            ])
              ToolTile(t),
          ],
        ),
      ),
    );
  }
}

/// Sem servidores: escolher o tipo já abre o cadastro certo.
class _AddFirstServer extends StatelessWidget {
  const _AddFirstServer();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.l10n.netNoServers, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(context.l10n.netNoServersHint, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in RemoteKind.values)
                ActionChip(
                  avatar: Icon(_kindLook(k).$1, size: 18, color: _kindLook(k).$2),
                  label: Text(k.label),
                  onPressed: () => editServer(
                    context,
                    draft: RemoteServer(kind: k, host: ''),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

(IconData, Color) _kindLook(RemoteKind kind) => switch (kind) {
  RemoteKind.sftp => (Icons.terminal_rounded, const Color(0xFF607D8B)),
  RemoteKind.smb => (Icons.computer_rounded, const Color(0xFF0288D1)),
  RemoteKind.webdav => (Icons.cloud_rounded, const Color(0xFF1BAF7A)),
  RemoteKind.ftp => (Icons.dns_rounded, const Color(0xFF8D6E63)),
  RemoteKind.s3 => (Icons.inventory_2_rounded, const Color(0xFFEF6C00)),
  RemoteKind.gdrive => (Icons.add_to_drive_rounded, const Color(0xFF1E88E5)),
};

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
        title: Text(ctx.l10n.netHostChangedTitle),
        content: Text(ctx.l10n.netHostChangedMessage(known, fingerprint)),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.l10n.netGotIt))],
      ),
    );
    return false;
  }
  final trust = await confirm(
    context,
    context.l10n.netFirstConnection(server.host),
    context.l10n.netCheckFingerprint(fingerprint),
    ok: context.l10n.netTrustConnect,
  );
  if (trust) app.trustHost(key, fingerprint);
  return trust;
}

/// Endereços prontos dos serviços mais comuns (o usuário só completa conta/bucket).
Map<RemoteKind, List<(String, String)>> _presets(AppLocalizations l10n) => {
  RemoteKind.webdav: [
    ('Yandex Disk', 'https://webdav.yandex.com'),
    ('pCloud', 'https://webdav.pcloud.com'),
    ('Koofr', 'https://app.koofr.net/dav/Koofr'),
    ('Nextcloud', l10n.netPresetNextcloud),
    ('4shared', 'https://webdav.4shared.com'),
  ],
  RemoteKind.s3: [
    ('Amazon S3', 's3.us-east-1.amazonaws.com'),
    ('Cloudflare R2', l10n.netPresetR2),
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
  final domain = TextEditingController(text: start?.domain);
  var ftpSecurity = start?.ftpSecurity ?? 'ftp';
  var ftpActive = start?.ftpActive ?? false;
  var keyAuth = start?.keyAuth ?? false;
  String? keyPem; // chave escolhida agora; null = mantém a já salva (se houver)
  final hadKey = existing?.keyAuth ?? false;
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(existing == null ? ctx.l10n.netNewServer : ctx.l10n.netEditServer),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                RemoteKind.sftp => ctx.l10n.netSftpHint,
                RemoteKind.webdav => ctx.l10n.netWebdavHint,
                RemoteKind.smb => ctx.l10n.netSmbHint,
                RemoteKind.ftp => ftpSecurity == 'ftp' ? ctx.l10n.netFtpPlainHint : ctx.l10n.netFtpTlsHint,
                RemoteKind.s3 => ctx.l10n.netS3Hint,
                RemoteKind.gdrive => ctx.l10n.netGdriveHint,
              }, style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
              if (_presets(ctx.l10n)[kind] case final presets?) ...[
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
              if (kind != RemoteKind.gdrive) ...[
                TextField(
                  controller: host,
                  keyboardType: kind == RemoteKind.webdav || kind == RemoteKind.s3
                      ? TextInputType.url
                      : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: switch (kind) {
                      RemoteKind.webdav => ctx.l10n.netAddressWebdav,
                      RemoteKind.s3 => ctx.l10n.netAddressS3,
                      _ => ctx.l10n.netAddressExample,
                    },
                  ),
                ),
                const SizedBox(height: 12),
                if (kind == RemoteKind.sftp || kind == RemoteKind.ftp) ...[
                  TextField(
                    controller: port,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: ctx.l10n.netPortDefault(
                        '${kind == RemoteKind.ftp && ftpSecurity == 'ftps' ? 990 : kind.defaultPort}',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: user,
                  decoration: InputDecoration(
                    labelText: kind == RemoteKind.s3 ? ctx.l10n.netAccessKey : ctx.l10n.netUser,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (kind == RemoteKind.ftp) ...[
                DropdownButtonFormField<String>(
                  initialValue: ftpSecurity,
                  decoration: InputDecoration(labelText: ctx.l10n.netEncryption),
                  isExpanded: true,
                  items: [
                    DropdownMenuItem(value: 'ftp', child: Text(ctx.l10n.netEncryptionNone)),
                    DropdownMenuItem(value: 'ftpes', child: Text(ctx.l10n.netTlsExplicit)),
                    DropdownMenuItem(value: 'ftps', child: Text(ctx.l10n.netTlsImplicit)),
                  ],
                  onChanged: (v) => setState(() => ftpSecurity = v ?? 'ftp'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(ctx.l10n.netActiveMode),
                  subtitle: Text(ctx.l10n.netActiveModeHint),
                  value: ftpActive,
                  onChanged: (v) => setState(() => ftpActive = v),
                ),
              ],
              if (kind == RemoteKind.smb) ...[
                TextField(
                  controller: domain,
                  decoration: InputDecoration(labelText: ctx.l10n.netDomain),
                ),
                const SizedBox(height: 12),
              ],
              if (kind == RemoteKind.sftp) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(ctx.l10n.netKeyLogin),
                  subtitle: Text(ctx.l10n.netKeyLoginHint),
                  value: keyAuth,
                  onChanged: (v) => setState(() => keyAuth = v),
                ),
                if (keyAuth)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.key_rounded),
                    title: Text(
                      keyPem != null
                          ? ctx.l10n.netKeyChosen
                          : hadKey
                          ? ctx.l10n.netKeySaved
                          : ctx.l10n.netKeyNone,
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        final pem = await _pickKey(ctx);
                        if (pem != null) setState(() => keyPem = pem);
                      },
                      child: Text(ctx.l10n.netChoose),
                    ),
                  ),
              ],
              TextField(
                controller: label,
                decoration: InputDecoration(labelText: ctx.l10n.netNickname),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l10n.cancel)),
          FilledButton(
            // Login por chave sem chave nenhuma não teria como conectar.
            onPressed: kind == RemoteKind.sftp && keyAuth && keyPem == null && !hadKey
                ? null
                : () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.save),
          ),
        ],
      ),
    ),
  );
  if (saved == true && kind == RemoteKind.gdrive) {
    if (context.mounted) await _addGoogleDrive(context, label.text.trim(), existing);
    return;
  }
  final h = host.text.trim();
  if (saved != true || h.isEmpty) return;
  final p = int.tryParse(port.text.trim());
  final server = RemoteServer(
    kind: kind,
    host: h,
    port: p != null && p > 0 && p < 65536 ? p : null,
    user: user.text.trim(),
    label: label.text.trim(),
    ftpSecurity: kind == RemoteKind.ftp ? ftpSecurity : 'ftp',
    ftpActive: kind == RemoteKind.ftp && ftpActive,
    domain: kind == RemoteKind.smb ? domain.text.trim() : '',
    keyAuth: kind == RemoteKind.sftp && keyAuth,
  );
  try {
    // O nome no cofre inclui usuário/host/porta: a chave salva passa para o servidor editado.
    final pem = keyPem ?? (hadKey ? await ServerPasswords.readKey(existing!) : null);
    if (existing != null) {
      await ServerPasswords.forgetKey(existing);
      // A senha salva era de outra coisa (senha da conta x senha da chave antiga).
      if (existing.keyAuth != server.keyAuth || keyPem != null) await ServerPasswords.forget(existing);
    }
    if (server.keyAuth && pem != null) await ServerPasswords.saveKey(server, pem);
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.netKeySaveFailed('$e'));
    return;
  }
  AppState.instance.saveServer(server, replacing: existing);
}

/// Lê a chave privada escolhida no aparelho; null (com aviso) se não for uma chave SSH.
Future<String?> _pickKey(BuildContext context) async {
  final l10n = context.l10n;
  final ssh = joinPath(AppState.instance.home, '.ssh');
  final picked = await pickFilesInFolders(
    context,
    title: l10n.netKeyFileTitle,
    accept: (_) => true, // id_rsa, id_ed25519 e afins não têm extensão
    start: Directory(ssh).existsSync() ? ssh : null,
  );
  final path = picked?.firstOrNull;
  if (path == null) return null;
  try {
    final file = File(path);
    if (await file.length() > 64 * 1024) throw FormatException(l10n.netKeyTooLarge);
    final pem = await file.readAsString();
    SSHKeyPair.isEncryptedPem(pem); // só confere o formato; decifrar fica para a conexão
    return pem;
  } on Object catch (e) {
    if (context.mounted) showSnack(context, l10n.netKeyInvalid('$e'));
    return null;
  }
}

/// Login Google com aviso de progresso; devolve a credencial ou null (cancelado/erro já avisado).
Future<String?> _googleLogin(BuildContext context) async {
  try {
    return await googleSignIn();
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.netGoogleLoginFailed('$e'));
    return null;
  }
}

Future<void> _addGoogleDrive(BuildContext context, String label, RemoteServer? existing) async {
  // No Android a conta vem do Play Services, que guarda uma autorização por app: duas contas Drive
  // cadastradas abririam sempre a mesma.
  final others = AppState.instance.servers.where((s) => s.kind == RemoteKind.gdrive && s != existing);
  if (Platform.isAndroid && others.isNotEmpty) {
    showSnack(context, context.l10n.netGoogleOneAccount);
    return;
  }
  final credential = await _googleLogin(context);
  if (credential == null) return;
  final fs = DriveFs(googleTokens(credential));
  try {
    final email = await fs.email();
    final server = RemoteServer(
      kind: RemoteKind.gdrive,
      host: 'drive.google.com',
      user: email,
      label: label.isEmpty ? 'Google Drive • $email' : label,
    );
    await ServerPasswords.save(server, credential);
    AppState.instance.saveServer(server, replacing: existing);
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.netDriveFailed('$e'));
  } finally {
    await fs.close();
  }
}

/// Senha digitada, a senha da chave privada (SFTP) ou, no Google Drive, o login na conta.
Future<String?> _askCredential(BuildContext context, RemoteServer server) async {
  if (server.kind == RemoteKind.gdrive) return _googleLogin(context);
  if (server.keyAuth) {
    final pem = await ServerPasswords.readKey(server);
    if (pem != null && !_encrypted(pem)) return ''; // chave sem senha: nada a perguntar
    if (!context.mounted) return null;
    return promptText(
      context,
      context.l10n.netKeyPasswordTitle,
      label: context.l10n.netKeyPassword,
      obscure: true,
      ok: context.l10n.netConnect,
    );
  }
  return promptText(
    context,
    server.kind == RemoteKind.s3
        ? context.l10n.netSecretKey
        : server.user.isEmpty
        ? context.l10n.netAccessPassword
        : context.l10n.netPasswordFor(server.user),
    label: server.kind == RemoteKind.s3 ? 'Secret Access Key' : context.l10n.netPasswordOptional,
    obscure: true,
    ok: context.l10n.netConnect,
  );
}

bool _encrypted(String pem) {
  try {
    return SSHKeyPair.isEncryptedPem(pem);
  } on Object {
    return true; // formato estranho: pergunta, e a conexão mostra o erro
  }
}
