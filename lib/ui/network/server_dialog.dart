import 'dart:io';

import 'package:dartssh2/dartssh2.dart' show SSHKeyPair;
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../../network/cloud_auth.dart';
import '../../network/drive_fs.dart';
import '../../network/dropbox_fs.dart';
import '../../network/google_auth.dart';
import '../../network/onedrive_fs.dart';
import '../../network/remote_fs.dart' show RemoteFs;
import '../../network/server_passwords.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

(IconData, Color) kindLook(RemoteKind kind) => switch (kind) {
  RemoteKind.sftp => (Icons.terminal_rounded, const Color(0xFF607D8B)),
  RemoteKind.smb => (Icons.computer_rounded, const Color(0xFF0288D1)),
  RemoteKind.webdav => (Icons.cloud_rounded, const Color(0xFF1BAF7A)),
  RemoteKind.ftp => (Icons.dns_rounded, const Color(0xFF8D6E63)),
  RemoteKind.s3 => (Icons.inventory_2_rounded, const Color(0xFFEF6C00)),
  RemoteKind.gdrive => (Icons.add_to_drive_rounded, const Color(0xFF1E88E5)),
  RemoteKind.dropbox => (Icons.cloud_circle_rounded, const Color(0xFF0061FF)),
  RemoteKind.onedrive => (Icons.cloud_rounded, const Color(0xFF0078D4)),
};

/// Primeira conexão SSH: mostra a impressão digital e pergunta. Se mudar depois, recusa
/// (pode ser outro computador se passando pelo servidor) — como o OpenSSH faz.
Future<bool> checkHostKey(BuildContext context, RemoteServer server, String fingerprint) async {
  final app = AppState.instance;
  final key = server.hostPort;
  final known = app.knownHosts[key];
  if (known == fingerprint) return true;
  if (!context.mounted) return false;
  if (known != null) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: LineIcon(Icons.gpp_bad_rounded, color: Theme.of(ctx).colorScheme.error),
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
                    // Sem a chave do serviço nesta versão, o login não abriria.
                    if (k == start?.kind || (cloudAppOf(k)?.available ?? true))
                      ChoiceChip(
                        label: Text(k.label),
                        selected: kind == k,
                        onSelected: (_) => setState(() => kind = k),
                      ),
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
                RemoteKind.dropbox || RemoteKind.onedrive => ctx.l10n.netCloudHint(kind.label),
              }, style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
              if (kind == RemoteKind.ftp && ftpSecurity == 'ftp') ...[
                const SizedBox(height: 8),
                WarningText(ctx.l10n.netFtpPlainWarning),
              ],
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
              if (kind != RemoteKind.gdrive && cloudAppOf(kind) == null) ...[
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
                    leading: const LineIcon(Icons.key_rounded),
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
  if (cloudAppOf(kind) case final app? when saved == true) {
    if (context.mounted) await _addCloud(context, kind, app, label.text.trim(), existing);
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
    if (context.mounted) showSnack(context, context.l10n.netKeySaveFailed(describeError(e)));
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
    if (context.mounted) showSnack(context, l10n.netKeyInvalid(describeError(e)));
    return null;
  }
}

/// Login Google com aviso de progresso; devolve a credencial ou null (cancelado/erro já avisado).
Future<String?> _googleLogin(BuildContext context) async {
  try {
    return await googleSignIn();
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.netGoogleLoginFailed(describeError(e)));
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
      label: label.isEmpty ? 'Google Drive · $email' : label,
    );
    await ServerPasswords.save(server, credential);
    AppState.instance.saveServer(server, replacing: existing);
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.netDriveFailed(describeError(e)));
  } finally {
    await fs.close();
  }
}

/// Login pelo navegador, com aviso de erro; devolve a credencial ou null (cancelado/erro já avisado).
Future<String?> _cloudLogin(BuildContext context, CloudApp app) async {
  try {
    return await cloudSignIn(app);
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.netCloudLoginFailed(app.name, describeError(e)));
    return null;
  }
}

Future<void> _addCloud(
  BuildContext context,
  RemoteKind kind,
  CloudApp app,
  String label,
  RemoteServer? existing,
) async {
  final credential = await _cloudLogin(context, app);
  if (credential == null) return;
  final tokens = cloudTokens(app, credential);
  final RemoteFs fs;
  final Future<String> Function() email;
  if (kind == RemoteKind.dropbox) {
    final d = DropboxFs(tokens);
    (fs, email) = (d, d.email);
  } else {
    final o = OneDriveFs(tokens);
    (fs, email) = (o, o.email);
  }
  try {
    final account = await email();
    final server = RemoteServer(
      kind: kind,
      host: kind == RemoteKind.dropbox ? 'dropbox.com' : 'onedrive.com',
      user: account,
      label: label.isEmpty ? '${app.name} · $account' : label,
    );
    await ServerPasswords.save(server, credential);
    AppState.instance.saveServer(server, replacing: existing);
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.netCloudFailed(app.name, describeError(e)));
  } finally {
    await fs.close();
  }
}

/// Senha digitada, a senha da chave privada (SFTP) ou, nas nuvens com login, a entrada na conta.
Future<String?> askCredential(BuildContext context, RemoteServer server) async {
  if (server.kind == RemoteKind.gdrive) return _googleLogin(context);
  if (cloudAppOf(server.kind) case final app?) return _cloudLogin(context, app);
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
