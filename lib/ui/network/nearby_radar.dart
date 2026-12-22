import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../network/device_link.dart';
import '../../network/nearby_share.dart';
import '../home/hub_tools.dart';
import '../shell.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'device_link_gate.dart';
import 'lan_scan_page.dart';

/// Topo da aba Rede: procura sozinho enquanto a aba está aberta e mostra cada aparelho com o Nexa. Um toque pede
/// acesso.
class NearbyRadar extends StatefulWidget {
  const NearbyRadar({super.key});

  @override
  State<NearbyRadar> createState() => _NearbyRadarState();
}

class _NearbyRadarState extends State<NearbyRadar> with WidgetsBindingObserver {
  static const _every = Duration(seconds: 12);
  static const _maxShown = 4;

  Timer? _timer;
  List<NearbyPeer> _peers = const [];
  bool _searching = false, _searchedOnce = false, _foreground = true;
  String _name = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Nav.instance.addListener(_sync);
    _loadName();
  }

  Future<void> _loadName() async {
    final name = await AppState.instance.shownName();
    if (mounted) setState(() => _name = name);
  }

  Future<void> _rename() async {
    final l10n = context.l10n, app = AppState.instance;
    final typed = await promptText(context, l10n.linkRename, initial: _name, label: l10n.linkRenameHint, ok: l10n.save);
    if (typed == null) return;
    final name = typed.isEmpty ? '' : cleanPeerName(typed);
    // Igual ao do sistema: não fixa, para acompanhar se ele mudar lá.
    app.updateSettings(app.settings.copyWith(shownName: name == await deviceName() ? '' : name));
    await _loadName();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void dispose() {
    _timer?.cancel();
    Nav.instance.removeListener(_sync);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    _sync();
  }

  /// Só procura com a aba à vista: fora dela, nada roda.
  void _sync() {
    final active = _foreground && Nav.instance.value == Nav.network;
    if (!active) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    if (_timer != null) return;
    _timer = Timer.periodic(_every, (_) => _search());
    _search();
  }

  Future<void> _search() async {
    // Outra tela por cima (ex.: já navegando no PC): espera voltar.
    if (_searching || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _searching = true;
    try {
      final found = await discoverPeers(port: linkDiscoveryPort, probe: linkProbe);
      found.sort(
        (a, b) => '${a.name} ${a.host}'.compareTo('${b.name} ${b.host}'),
      ); // cada um fica sempre no mesmo lugar
      if (mounted) setState(() => _peers = found);
    } on Object catch (e) {
      debugPrint('Busca de aparelhos: $e'); // sem rede: a própria tela já diz que não há ninguém
      if (mounted) setState(() => _peers = const []);
    } finally {
      _searching = false;
      if (mounted) setState(() => _searchedOnce = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 11.5, height: 1.4, color: scheme.onSurfaceVariant);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_peers.isEmpty)
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: scheme.secondaryContainer, shape: BoxShape.circle),
                    child: Center(
                      child: LineIcon(Icons.wifi_tethering_rounded, size: 22, color: scheme.onSecondaryContainer),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _searchedOnce ? l10n.linkRadarNone : l10n.netSearching,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(l10n.linkRadarHint, style: muted),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              Text(l10n.linkRadarTap, style: muted),
              for (final p in _peers.take(_maxShown))
                LineRow(
                  key: ValueKey(p),
                  icon: IconBadge(
                    p.desktop ? Icons.computer_rounded : Icons.smartphone_rounded,
                    toolColor(p.desktop ? 'pc' : 'send'),
                    size: 40,
                  ),
                  title: p.name,
                  subtitle: p.host,
                  trailing: LineIcon(Icons.chevron_right_rounded, size: 18, color: scheme.onSurfaceVariant),
                  onTap: () => connectToPeer(context, p),
                ),
              if (_peers.length > _maxShown)
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LanScanPage())),
                  child: Text(l10n.netAndMore(_peers.length - _maxShown)),
                ),
            ],
            const SizedBox(height: 12),
            _visibility(scheme),
          ],
        ),
      ),
    );
  }

  Widget _visibility(ColorScheme scheme) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final l10n = context.l10n;
        final on = app.settings.linkVisible;
        void toggle(bool v) => app.updateSettings(app.settings.copyWith(linkVisible: v));
        return Column(
          children: [
            Divider(height: 1, color: scheme.outlineVariant),
            InkWell(
              onTap: _rename,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Align(
                  heightFactor: 1,
                  // Com letra grande o nome desce para a linha de baixo.
                  child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      children: [
                        Text(l10n.linkRename, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
                        Text(
                          _name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Divider(height: 1, color: scheme.outlineVariant),
            MergeSemantics(
              child: InkWell(
                onTap: () => toggle(!on),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    children: [
                      Expanded(child: Text(l10n.linkVisible, style: const TextStyle(fontSize: 13))),
                      SizedBox(
                        width: 44,
                        child: FittedBox(
                          child: Switch(value: on, onChanged: toggle),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
