import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../network/device_link.dart';
import '../../network/nearby_share.dart';
import '../home/hub_tools.dart';
import '../shell.dart';
import '../widgets/common.dart';
import 'device_link_gate.dart';
import 'lan_scan_page.dart';

/// Topo da aba Rede: procura sozinho enquanto a aba está aberta e mostra cada aparelho com o Nexa em volta
/// deste. Um toque pede acesso.
class NearbyRadar extends StatefulWidget {
  const NearbyRadar({super.key});

  @override
  State<NearbyRadar> createState() => _NearbyRadarState();
}

class _NearbyRadarState extends State<NearbyRadar> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _every = Duration(seconds: 12);
  static const _maxShown = 4;
  static const _maxPulses = 5; // cerca de um minuto

  late final _sweep = AnimationController(vsync: this, duration: const Duration(seconds: 3));
  Timer? _timer;
  List<NearbyPeer> _peers = const [];
  bool _searching = false, _searchedOnce = false, _foreground = true;
  String _name = '';
  int _pulses = 0;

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
    _sweep.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    _sync();
  }

  /// Só procura e anima com a aba à vista: fora dela, nada roda.
  void _sync() {
    final active = _foreground && Nav.instance.value == Nav.network;
    if (!active) {
      _timer?.cancel();
      _timer = null;
      _sweep.stop();
      return;
    }
    if (_timer != null) return;
    _pulses = 0;
    _timer = Timer.periodic(_every, (_) => _search());
    _search();
  }

  Future<void> _search() async {
    // Outra tela por cima (ex.: já navegando no PC): espera voltar.
    if (_searching || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _searching = true;
    // Uma onda por busca, só no começo: animar sem parar gastava a bateria de quem deixava a aba aberta.
    if (_pulses++ < _maxPulses && !MediaQuery.disableAnimationsOf(context)) _sweep.forward(from: 0);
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
    final shown = _peers.take(_maxShown).toList();
    return Card(
      child: Column(
        children: [
          SizedBox(
            height: 232,
            child: LayoutBuilder(
              builder: (context, box) {
                final center = Offset(box.maxWidth / 2, box.maxHeight / 2);
                return Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(child: CustomPaint(painter: _RingsPainter(_sweep, scheme.primary))),
                    ),
                    Positioned(
                      left: center.dx - 30,
                      top: center.dy - 30,
                      child: IconBadge(
                        Platform.isAndroid ? Icons.smartphone_rounded : Icons.computer_rounded,
                        scheme.outline,
                        size: 60,
                      ),
                    ),
                    for (final (i, p) in shown.indexed)
                      _place(center, min(box.maxWidth * .34, 190), i, shown.length, _PeerDot(p)),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              _peers.isNotEmpty
                  ? l10n.linkRadarTap
                  : _searchedOnce
                  ? l10n.linkRadarNone
                  : l10n.netSearching,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (_peers.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(
                l10n.linkRadarHint,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          if (_peers.length > _maxShown)
            TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LanScanPage())),
              child: Text(l10n.netAndMore(_peers.length - _maxShown)),
            ),
          const SizedBox(height: 8),
          _visibility(scheme),
        ],
      ),
    );
  }

  Widget _visibility(ColorScheme scheme) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final on = app.settings.linkVisible;
        // Não é SwitchListTile: ela junta tudo em um item só e o leitor de tela não alcançaria o lápis.
        return ListTile(
          dense: true,
          leading: Icon(on ? Icons.visibility_rounded : Icons.visibility_off_rounded, color: scheme.onSurfaceVariant),
          title: on
              ? Row(
                  children: [
                    Flexible(
                      child: Text(context.l10n.linkVisibleAs(_name), maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                    IconButton(
                      tooltip: context.l10n.linkRename,
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      onPressed: _rename,
                    ),
                  ],
                )
              : Text(context.l10n.linkHidden),
          trailing: Semantics(
            label: context.l10n.linkVisible,
            child: Switch(
              value: on,
              onChanged: (v) => app.updateSettings(app.settings.copyWith(linkVisible: v)),
            ),
          ),
        );
      },
    );
  }

  /// Um aparelho de cada lado, depois os cantos: nunca em cima do centro nem um do outro.
  static Widget _place(Offset center, double dx, int i, int count, Widget child) {
    final spots = count <= 2
        ? const [Offset(1, 0), Offset(-1, 0)]
        : const [Offset(1, -.6), Offset(-1, -.6), Offset(1, .6), Offset(-1, .6)];
    final at = center + Offset(spots[i].dx * dx, spots[i].dy * 92);
    return Positioned(left: at.dx - _PeerDot.width / 2, top: at.dy - _PeerDot.height / 2, child: child);
  }
}

class _PeerDot extends StatelessWidget {
  const _PeerDot(this.peer);
  final NearbyPeer peer;

  static const width = 116.0, height = 112.0;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(peer),
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 350),
    curve: Curves.easeOutBack,
    builder: (context, t, child) => Transform.scale(scale: t, child: child),
    child: SizedBox(
      width: width,
      height: height,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => connectToPeer(context, peer),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconBadge(
              peer.desktop ? Icons.computer_rounded : Icons.smartphone_rounded,
              toolColor(peer.desktop ? 'pc' : 'send'),
              size: 56,
            ),
            const SizedBox(height: 6),
            Text(
              peer.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(height: 1.2, fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            Text(
              peer.host,
              maxLines: 1,
              style: TextStyle(height: 1.2, fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Anéis fixos e uma onda que sai do centro.
class _RingsPainter extends CustomPainter {
  _RingsPainter(this.wave, this.color) : super(repaint: wave);
  final Animation<double> wave;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final reach = max(size.width, size.height) * .55;
    canvas.clipRect(Offset.zero & size);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(center, reach * i / 4, line..color = color.withValues(alpha: .20 - i * .035));
    }
    if (wave.value == 0) return;
    canvas.drawCircle(center, reach * wave.value, Paint()..color = color.withValues(alpha: .22 * (1 - wave.value)));
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.color != color;
}
