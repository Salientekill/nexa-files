import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../l10n/l10n.dart';
import '../../network/google_auth.dart';
import '../../network/net_util.dart' show networkErrorText;
import '../../network/remote_fs.dart';
import '../../network/server_passwords.dart';
import '../app_lock.dart';
import '../browser/browser_controller.dart';
import '../home/hub_tools.dart';
import '../floating_nav_bar.dart';
import '../widgets/common.dart';
import 'auto_backup_page.dart';
import 'device_link_gate.dart';
import 'ftp_server_page.dart';
import 'lan_scan_page.dart';
import 'nearby_page.dart';
import 'nearby_radar.dart';
import 'remote_browser_page.dart';
import 'server_dialog.dart';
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
    final password = saved ?? await askCredential(context, server);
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
      final fs = await RemoteFs.connect(server, password, checkHostKey: (fp) => checkHostKey(context, server, fp));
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
      showSnack(context, context.l10n.netConnectFailed(networkErrorText(e)));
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
            final padding = EdgeInsets.fromLTRB(16, 0, 16, pageEnd(context, extra: app.tasks.isEmpty ? 24 : 110));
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
                  leading: IconBadge(kindLook(s.kind).$1, kindLook(s.kind).$2),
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
    valueListenable: linkGuests,
    builder: (context, guests, _) => Column(
      children: [
        for (final guest in guests)
          Padding(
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
                trailing: FilledButton.tonal(
                  onPressed: () => stopLinkSharing(guest),
                  child: Text(context.l10n.netStop),
                ),
              ),
            ),
          ),
      ],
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
                  avatar: Icon(kindLook(k).$1, size: 18, color: kindLook(k).$2),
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
