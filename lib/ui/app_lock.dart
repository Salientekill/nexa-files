import 'dart:async';
import 'dart:io';

import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../l10n/l10n.dart';
import 'widgets/line_icon.dart';

const _relockAfter = Duration(seconds: 30);
final _auth = LocalAuthentication();

/// Digital, rosto ou PIN/padrão do aparelho (o que estiver configurado).
Future<bool> authenticateDevice(String reason) async {
  if (!Platform.isAndroid && !Platform.isWindows) return false; // sem suporte no Linux: o bloqueio não liga
  try {
    if (!await _auth.isDeviceSupported()) return false;
    return await _auth.authenticate(localizedReason: reason);
  } on Object {
    return false;
  }
}

/// O aparelho ainda tem algum bloqueio de tela? null = não deu para saber (erro passageiro).
Future<bool?> deviceLockAvailable() async {
  try {
    return await _auth.isDeviceSupported();
  } on Object {
    return null;
  }
}

/// "Senha para abrir o app" (como a proteção do ES): cobre o app inteiro ao abrir e ao voltar
/// depois de [_relockAfter] fora dele.
class AppLock extends StatefulWidget {
  const AppLock({super.key, required this.child});
  final Widget child;

  /// O app está (ou pode estar) atrás da tela de senha: bloqueado, ou fora da tela e ainda sem conferir o tempo.
  static final covered = ValueNotifier(false);

  /// Termina quando a pessoa estiver de fato vendo o app. Para o que não pode começar escondido atrás do bloqueio.
  static Future<void> whenOpen() async {
    if (!covered.value) return;
    final open = Completer<void>();
    void check() {
      if (!covered.value && !open.isCompleted) open.complete();
    }

    covered.addListener(check);
    await open.future;
    covered.removeListener(check);
  }

  @override
  State<AppLock> createState() => _AppLockState();
}

class _AppLockState extends State<AppLock> with WidgetsBindingObserver {
  late bool _locked = AppState.instance.settings.appLock;
  DateTime? _leftAt;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppLock.covered.value = _locked;
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!AppState.instance.settings.appLock || _asking) return;
    // Windows não passa por "paused": minimizar chega como "hidden".
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _leftAt ??= DateTime.now();
      AppLock.covered.value = true;
    }
    if (state == AppLifecycleState.resumed && _leftAt != null) {
      final away = DateTime.now().difference(_leftAt!);
      _leftAt = null;
      if (away >= _relockAfter) {
        setState(() => _locked = true);
        _unlock();
      }
      AppLock.covered.value = _locked;
    }
  }

  Future<void> _unlock() async {
    if (_asking) return;
    // A pessoa tirou o PIN/digital do aparelho depois de ligar o bloqueio: não pode ficar trancada fora.
    // Só desliga com um "não" explícito: um erro passageiro não pode remover a proteção.
    if (await deviceLockAvailable() == false) {
      final app = AppState.instance;
      app.updateSettings(app.settings.copyWith(appLock: false));
      if (mounted) setState(() => _locked = false);
      AppLock.covered.value = false;
      return;
    }
    _asking = true;
    final ok = await authenticateDevice(currentL10n.uiUnlockReason);
    _asking = false;
    if (ok && mounted) {
      setState(() => _locked = false);
      AppLock.covered.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_locked) return widget.child;
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        // Mantém o app montado (estado preservado), mas invisível e sem toques.
        Offstage(child: widget.child),
        Positioned.fill(
          child: Material(
            color: scheme.surface,
            child: SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset('assets/icon/logo.png', width: 88, height: 88),
                    const SizedBox(height: 20),
                    Text(context.l10n.uiLocked, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _unlock,
                      icon: const LineIcon(Icons.fingerprint_rounded),
                      label: Text(context.l10n.uiUnlock),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
