import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../l10n/l10n.dart';
import '../../network/cloud_auth.dart';
import '../../network/google_auth.dart';
import '../../network/net_util.dart' show networkErrorText;
import '../../network/remote_fs.dart';
import '../../network/server_passwords.dart';
import '../app_lock.dart';
import '../browser/browser_controller.dart';
import '../home/hub_tools.dart';
import '../floating_nav_bar.dart';
import '../settings_page.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import '../widgets/menu_button.dart';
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
      // A senha salva pode ter mudado no servidor: esquece e pede de novo na próxima tentativa. Nas nuvens
      // com login, só quando elas dizem que o acesso acabou; queda de rede não pode custar um novo login.
      final byLogin = server.kind == RemoteKind.gdrive || cloudAppOf(server.kind) != null;
      final stale = !byLogin || (e is GoogleAuthException && e.revoked) || (e is CloudAuthException && e.revoked);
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
        appBar: AppBar(
          toolbarHeight: 48,
          leadingWidth: 48,
          titleSpacing: 0,
          leading: const MenuButton(),
          title: Text(context.l10n.netTitle),
          actions: [
            IconButton(
              tooltip: context.l10n.netScanTitle,
              icon: const LineIcon(Icons.search_rounded, size: 22),
              onPressed: () => _push(context, const LanScanPage()),
            ),
            PopupMenuButton<Widget>(
              tooltip: context.l10n.browserMoreOptions,
              onSelected: (page) => _push(context, page),
              itemBuilder: (_) => [
                PopupMenuItem(value: const TransferHistoryPage(), child: Text(context.l10n.netHistory)),
                PopupMenuItem(value: const SettingsPage(), child: Text(context.l10n.settings)),
              ],
            ),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, box) {
            const around = [_GuestBanner(), NearbyRadar()];
            final rest = [const SizedBox(height: 9), _Shortcuts(folder: folder), ..._servers(context)];
            final padding = EdgeInsets.fromLTRB(12, 8, 12, pageEnd(context, extra: app.tasks.isEmpty ? 24 : 110));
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
      SectionHeader(context.l10n.netSectionServers),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _SmallButton(Icons.search_rounded, context.l10n.netScanTitle, () => _push(context, const LanScanPage())),
          _SmallButton(Icons.add_rounded, context.l10n.netAddShort, () => editServer(context)),
        ],
      ),
      const SizedBox(height: 10),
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
                    [s.kind.label, if (s.label.isNotEmpty) s.host, if (s.user.isNotEmpty) s.user].join(' · '),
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
                leading: const LineIcon(Icons.lock_open_rounded),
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
    return GridView(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisExtent: 60 + MediaQuery.textScalerOf(context).scale(11) * (largeText(context) ? 2.5 : 1.3),
      ),
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final t in [
          tool('send', Icons.send_to_mobile_rounded, l10n.netSend, toolColor('send'), const NearbyPage(send: true)),
          tool('receive', Icons.download_rounded, l10n.netReceive, const Color(0xFF0EA5E9), const NearbyPage()),
          tool('pc', Icons.language_rounded, l10n.netInBrowser, toolColor('pc'), WifiSharePage(root: folder)),
          tool('ftp', Icons.dns_rounded, l10n.netFtpTitle, const Color(0xFF546E7A), FtpServerPage(root: folder)),
          tool('backup', Icons.cloud_upload_rounded, l10n.netBackupShort, toolColor('backup'), const AutoBackupPage()),
          tool('history', Icons.history_rounded, l10n.netHistory, const Color(0xFF8E7CF0), const TransferHistoryPage()),
        ])
          ToolTile(t, labelLines: largeText(context) ? 2 : 1),
      ],
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        backgroundColor: dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow,
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      onPressed: onTap,
      icon: LineIcon(icon, size: 18, color: scheme.onSurface),
      label: Text(label),
    );
  }
}

/// Sem servidores: tocar já abre o cadastro, onde se escolhe o tipo.
class _AddFirstServer extends StatelessWidget {
  const _AddFirstServer();

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      child: InkWell(
        onTap: () => editServer(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity, // o cartão ocupa a largura toda também no tablet
                child: Center(child: LineIcon(Icons.dns_rounded, size: 28, color: muted)),
              ),
              const SizedBox(height: 6),
              Text(context.l10n.netNoServers, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(
                context.l10n.netNoServersHint,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, height: 1.45, color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
