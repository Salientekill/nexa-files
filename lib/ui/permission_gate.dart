import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/app_state.dart';
import '../core/platform_bridge.dart';

/// No Android, um gerenciador de arquivos precisa de "Acesso a todos os arquivos" (Android 11+)
/// ou da permissão de armazenamento clássica (Android 10 e anteriores).
class PermissionGate extends StatefulWidget {
  const PermissionGate({super.key, required this.child});
  final Widget child;

  @override
  State<PermissionGate> createState() => _PermissionGateState();
}

class _PermissionGateState extends State<PermissionGate> with WidgetsBindingObserver {
  bool? _granted;

  Permission _permission = Permission.storage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Volta das Configurações do sistema: verifica de novo.
    if (state == AppLifecycleState.resumed && _granted == false) _check();
  }

  Future<void> _check() async {
    if (!Platform.isAndroid) {
      setState(() => _granted = true);
      return;
    }
    _permission = await androidSdkInt() >= 30 ? Permission.manageExternalStorage : Permission.storage;
    final granted = await _permission.isGranted;
    if (granted && _granted != true) await AppState.instance.refreshVolumes();
    if (mounted) setState(() => _granted = granted);
  }

  Future<void> _request() async {
    final status = await _permission.request();
    if (status.isPermanentlyDenied) await openAppSettings();
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    if (_granted == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_granted!) return widget.child;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(28)),
                child: Icon(Icons.folder_special_rounded, size: 48, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(height: 28),
              Text(
                'Bem-vindo ao Nexa Files',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Text(
                'Para navegar, copiar, analisar e limpar seus arquivos, o Nexa Files precisa de acesso '
                'ao armazenamento. Nada sai do seu aparelho sem você pedir.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _request,
                  icon: const Icon(Icons.lock_open_rounded),
                  label: const Padding(padding: EdgeInsets.all(14), child: Text('Permitir acesso')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
