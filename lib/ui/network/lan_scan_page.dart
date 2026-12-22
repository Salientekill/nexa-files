import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../network/device_link.dart';
import '../../network/lan_scan.dart';
import '../../network/nearby_share.dart';
import '../widgets/common.dart';
import '../home/hub_tools.dart';
import 'device_link_gate.dart';
import 'server_dialog.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// Procura na rede Wi-Fi: aparelhos com o Nexa (um toque pede acesso) e PCs, NAS e servidores para cadastrar.
class LanScanPage extends StatefulWidget {
  const LanScanPage({super.key});

  @override
  State<LanScanPage> createState() => _LanScanPageState();
}

class _LanScanPageState extends State<LanScanPage> {
  final _found = <String, LanHost>{};
  List<NearbyPeer> _peers = const [];
  double _progress = 0;
  bool _running = true, _cancel = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _cancel = true;
    super.dispose();
  }

  void _again() {
    setState(() {
      _found.clear();
      _peers = const [];
      _progress = 0;
      _running = true;
    });
    _scan();
  }

  Future<void> _scan() async {
    try {
      final peers = await discoverPeers(port: linkDiscoveryPort, probe: linkProbe);
      if (mounted) setState(() => _peers = peers);
    } on Object catch (e) {
      if (mounted) showSnack(context, context.l10n.netCastSearchFailed(describeError(e)));
    }
    if (_cancel) return;
    final ips = await lanCandidates();
    final hosts = await scanLan(
      ips,
      cancelled: () => _cancel,
      onFound: (h) {
        if (mounted) setState(() => _found[h.ip] = h);
      },
      onProgress: (done, total) {
        if (mounted && done % 20 == 0) setState(() => _progress = done / total);
      },
    );
    if (!mounted) return;
    setState(() {
      for (final h in hosts) {
        _found[h.ip] = h; // agora com o nome, quando houver
      }
      _running = false;
      _progress = 1;
    });
  }

  Future<void> _allowFirewall() async {
    final l10n = context.l10n;
    final ok = await allowInWindowsFirewall();
    if (mounted) showSnack(context, ok ? l10n.linkFirewallDone : l10n.linkFirewallFailed);
  }

  @override
  Widget build(BuildContext context) {
    final hosts = _found.values.toList();
    final l10n = context.l10n;
    final app = AppState.instance;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.linkTitle),
        bottom: _running
            ? PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: LinearProgressIndicator(value: _progress),
              )
            : null,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          SectionHeader(
            l10n.linkDevices,
            trailing: TextButton.icon(
              onPressed: _running ? null : _again,
              icon: const LineIcon(Icons.refresh_rounded),
              label: Text(_running ? l10n.netSearching : l10n.linkSearchAgain),
            ),
          ),
          Card(
            child: Column(
              children: [
                for (final p in _peers)
                  ListTile(
                    leading: IconBadge(
                      p.desktop ? Icons.computer_rounded : Icons.smartphone_rounded,
                      toolColor(p.desktop ? 'pc' : 'send'),
                    ),
                    title: Text(p.name),
                    subtitle: Text('${p.host} • ${l10n.linkTapToConnect}'),
                    trailing: const LineIcon(Icons.chevron_right_rounded),
                    onTap: () => connectToPeer(context, p),
                  ),
                if (_peers.isEmpty)
                  ListTile(
                    leading: const LineIcon(Icons.radar_rounded),
                    title: Text(_running ? l10n.netSearching : l10n.linkNone),
                    subtitle: Text(l10n.linkNoneHint),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListenableBuilder(
                  listenable: app,
                  builder: (context, _) => SwitchListTile(
                    title: Text(l10n.linkVisible),
                    subtitle: Text(l10n.linkVisibleHint),
                    value: app.settings.linkVisible,
                    onChanged: (v) => app.updateSettings(app.settings.copyWith(linkVisible: v)),
                  ),
                ),
                if (Platform.isWindows)
                  ListTile(
                    title: Text(l10n.linkFirewall),
                    subtitle: Text(l10n.linkFirewallHint),
                    trailing: const LineIcon(Icons.shield_outlined),
                    onTap: _allowFirewall,
                  ),
              ],
            ),
          ),
          if (hosts.isNotEmpty) ...[
            SectionHeader(l10n.linkOtherServers),
            Card(
              child: Column(
                children: [
                  for (final h in hosts)
                    ListTile(
                      leading: IconBadge(Icons.computer_rounded, toolColor('scan')),
                      title: Text(h.name ?? h.ip),
                      subtitle: Text(h.name == null ? context.l10n.netTapServiceToAdd : h.ip),
                      trailing: Wrap(
                        spacing: 6,
                        children: [
                          for (final k in h.services)
                            ActionChip(
                              label: Text(k.label),
                              onPressed: () => editServer(
                                context,
                                draft: RemoteServer(kind: k, host: h.ip, label: h.name ?? ''),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
