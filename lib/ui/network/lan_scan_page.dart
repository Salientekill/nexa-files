import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../network/lan_scan.dart';
import '../widgets/common.dart';
import '../home/hub_tools.dart';
import 'network_page.dart';

/// Procura PCs, NAS e servidores (SMB, SFTP, FTP) na rede Wi-Fi e cadastra com um toque.
class LanScanPage extends StatefulWidget {
  const LanScanPage({super.key});

  @override
  State<LanScanPage> createState() => _LanScanPageState();
}

class _LanScanPageState extends State<LanScanPage> {
  final _found = <String, LanHost>{};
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

  Future<void> _scan() async {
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

  @override
  Widget build(BuildContext context) {
    final hosts = _found.values.toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Procurar na rede'),
        bottom: _running
            ? PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: LinearProgressIndicator(value: _progress),
              )
            : null,
      ),
      body: hosts.isEmpty
          ? EmptyState(
              icon: Icons.radar_rounded,
              title: _running ? 'Procurando…' : 'Nada encontrado',
              message: _running
                  ? 'Testando os aparelhos da sua rede Wi-Fi.'
                  : 'Confira se o PC tem pastas compartilhadas ou um servidor SFTP/FTP ligado.',
            )
          : ListView(
              children: [
                for (final h in hosts)
                  ListTile(
                    leading: IconBadge(Icons.computer_rounded, toolColor('scan')),
                    title: Text(h.name ?? h.ip),
                    subtitle: Text(h.name == null ? 'Toque no serviço para cadastrar' : h.ip),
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
    );
  }
}
