import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../l10n/l10n.dart';
import 'apps/app_leftovers.dart';
import 'browser/browser_controller.dart';
import 'shell.dart';

/// Avisa quando um pendrive (OTG) ou cartão de memória é conectado, com atalho para abrir.
class VolumeWatcher extends StatefulWidget {
  const VolumeWatcher({super.key});

  @override
  State<VolumeWatcher> createState() => _VolumeWatcherState();
}

class _VolumeWatcherState extends State<VolumeWatcher> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // O Android não avisa o app de montagens: confere de tempos em tempos enquanto ele está aberto.
    _watch();
    // Aberto pela notificação de app removido (ou com algo pendente): oferece limpar os restos.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) offerRemovedAppCleanup(context);
    });
  }

  void _watch() => _timer ??= Timer.periodic(const Duration(seconds: 5), (_) => _check());

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _timer?.cancel();
      _timer = null;
    }
    if (state != AppLifecycleState.resumed) return;
    _watch();
    _check();
    offerRemovedAppCleanup(context);
  }

  Future<void> _check() async {
    final app = AppState.instance;
    final old = app.volumes;
    final before = {for (final v in old) v.path};
    await app.refreshVolumes(quiet: true);
    if (!mounted || before.isEmpty) return;
    final now = {for (final v in app.volumes) v.path};
    final browser = BrowserController.instance;
    for (final v in old.where((v) => v.removable && !now.contains(v.path))) {
      browser.closeWithin(v.path);
      if (browser.tabs.isEmpty && Nav.instance.value == Nav.files) Nav.instance.value = Nav.home;
    }
    if (!app.settings.volumeAlerts) return;
    for (final v in app.volumes.where((v) => !before.contains(v.path))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.uiVolumeConnected(v.label)),
          action: SnackBarAction(label: context.l10n.open, onPressed: () => Nav.instance.openPlace(v.path)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
