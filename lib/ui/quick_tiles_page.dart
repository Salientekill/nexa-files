import 'package:material_ui/material_ui.dart';

import '../core/quick_tiles.dart';
import '../l10n/l10n.dart';
import 'widgets/common.dart';
import 'widgets/line_icon.dart';

/// Aparência > Painel rápido: põe os botões do Nexa ao lado do Wi-Fi e da lanterna.
class QuickTilesPage extends StatefulWidget {
  const QuickTilesPage({super.key});

  @override
  State<QuickTilesPage> createState() => _QuickTilesPageState();
}

class _QuickTilesPageState extends State<QuickTilesPage> with WidgetsBindingObserver {
  QuickTilesState? _state;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Voltou da edição do painel: pode ter posto ou tirado botões.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final state = await QuickTiles.state();
    if (mounted) setState(() => _state = state);
  }

  Future<void> _add(QuickTile tile) async {
    if (_asking) return;
    setState(() => _asking = true);
    final added = await QuickTiles.ask(tile);
    await _load();
    if (!mounted) return;
    setState(() => _asking = false);
    // Depois de algumas recusas o Android para de perguntar: sobra a edição do painel.
    if (!added) showSnack(context, context.l10n.tilesNotAdded);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme, state = _state;
    final muted = TextStyle(fontSize: 13.5, height: 1.45, color: scheme.onSurfaceVariant);
    final rows = [
      (QuickTile.scan, Icons.document_scanner_rounded, l.scanTool, l.tilesScanHint),
      (QuickTile.pc, Icons.computer_rounded, l.homeToolPc, l.tilesPcHint),
      (QuickTile.clean, Icons.cleaning_services_rounded, l.tilesClean, l.tilesCleanHint),
      (QuickTile.send, Icons.send_rounded, l.homeToolSend, l.tilesSendHint),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.tilesTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: Text(l.tilesIntro, style: muted),
          ),
          for (final (tile, icon, title, hint) in rows)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              leading: LineIcon(icon),
              title: Text(title),
              subtitle: Text(hint, style: const TextStyle(fontSize: 12.5)),
              trailing: state == null
                  ? null
                  : state.added.contains(tile)
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        LineIcon(Icons.check_rounded, size: 18, color: scheme.onSurfaceVariant),
                        Text(l.tilesAdded, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
                      ],
                    )
                  : state.canAsk
                  ? FilledButton.tonal(
                      style: FilledButton.styleFrom(shape: const StadiumBorder(), visualDensity: VisualDensity.compact),
                      onPressed: _asking ? null : () => _add(tile),
                      child: Text(l.tilesAdd),
                    )
                  : null,
            ),
          if (state != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Text(state.canAsk ? l.tilesRemoveHow : l.tilesByHand, style: muted),
            ),
        ],
      ),
    );
  }
}
