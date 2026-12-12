import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_state.dart';
import '../../core/apps.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../browser/entry_actions.dart';
import '../shell.dart';
import '../widgets/common.dart';

enum _AppSort { name, size, updated }

/// Gerenciador de apps (Android): busca, ordenação, backup do APK, compartilhar e desinstalar.
class AppsPage extends StatefulWidget {
  const AppsPage({super.key});

  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> with WidgetsBindingObserver {
  List<AppInfo>? _apps;
  String? _error;
  bool _showSystem = false;
  _AppSort _sort = _AppSort.name;
  String _query = '';
  Completer<void>? _resumed; // a desinstalação espera a volta da tela do sistema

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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Voltou da tela de desinstalação do sistema: atualiza a lista.
    if (state != AppLifecycleState.resumed) return;
    _load();
    _resumed?.complete();
    _resumed = null;
  }

  Future<void> _load() async {
    try {
      final apps = await listApps();
      if (mounted) setState(() => _apps = apps);
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  List<AppInfo> get _visible {
    final q = _query.toLowerCase();
    final list = _apps!
        .where((a) => (_showSystem || !a.system) && (q.isEmpty || '${a.label} ${a.package}'.toLowerCase().contains(q)))
        .toList();
    switch (_sort) {
      case _AppSort.name:
        break; // já vem por nome
      case _AppSort.size:
        list.sort((a, b) => b.size.compareTo(a.size));
      case _AppSort.updated:
        list.sort((a, b) => b.updated.compareTo(a.updated));
    }
    return list;
  }

  /// true = o backup ficou salvo.
  Future<bool> _backup(AppInfo app, {bool share = false}) async {
    try {
      final dir = await backupDir();
      final plan = await planBackup(app, dir);
      if (plan.parts.isNotEmpty) {
        if (!mounted) return false;
        if (!await runJobDialog(context, 'Salvando ${app.label}…', zipJob(plan.parts, plan.target))) return false;
      }
      if (!mounted) return true;
      if (share) {
        await SharePlus.instance.share(ShareParams(files: [XFile(plan.target)]));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup salvo em ${AppState.instance.friendlyPath(dir)}'),
            action: SnackBarAction(
              label: 'Abrir pasta',
              onPressed: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                Nav.instance.openFolder(dir);
              },
            ),
          ),
        );
      }
      return true;
    } on Object catch (e) {
      if (mounted) showSnack(context, 'Não foi possível salvar o APK: $e');
      return false;
    }
  }

  /// Backup opcional antes, e oferta de apagar as pastas que o app deixou depois (Configurações > Apps).
  Future<void> _uninstall(AppInfo app) async {
    final s = AppState.instance.settings;
    // Sem o backup pedido, não desinstala: o APK poderia não existir mais em lugar nenhum.
    if (s.backupBeforeUninstall && !await _backup(app)) return;
    final resumed = _resumed = Completer<void>();
    try {
      await uninstallApp(app.package);
    } on PlatformException catch (e) {
      _resumed = null;
      if (mounted) showSnack(context, 'Não foi possível desinstalar: ${e.message}');
      return;
    }
    if (!s.offerCleanAppFolders) return;
    await resumed.future;
    // O sistema pode terminar de remover um instante depois de fechar a tela.
    for (var i = 0; i < 5 && await isAppInstalled(app.package); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
    if (await isAppInstalled(app.package) || !mounted) return; // cancelou
    final dirs = appLeftoverDirs(primaryStorage(), app.package);
    if (dirs.isEmpty) return;
    final ok = await confirm(
      context,
      'Apagar as pastas de ${app.label}?',
      'O app foi removido, mas deixou:\n${dirs.map(AppState.instance.friendlyPath).join('\n')}',
      ok: 'Apagar',
      destructive: true,
    );
    if (!ok) return;
    var failed = 0;
    for (final d in dirs) {
      try {
        await deletePermanently(d);
      } on FileSystemException {
        failed++; // Android 11+ pode bloquear Android/data e obb
      }
    }
    if (!mounted) return;
    showSnack(
      context,
      failed == 0
          ? plural(dirs.length, 'pasta apagada', 'pastas apagadas')
          : '${plural(dirs.length - failed, 'pasta apagada', 'pastas apagadas')}; o Android não deixou apagar $failed',
    );
  }

  Future<void> _actions(AppInfo app) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        void run(Future<void> Function() action) {
          Navigator.pop(ctx);
          action();
        }

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: _AppIcon(app.package, size: 48),
                  title: Text(app.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    '${app.package}\nVersão ${app.version} • ${formatBytes(app.size)}'
                    '${app.splits.isNotEmpty ? ' • ${app.splits.length + 1} partes' : ''}',
                  ),
                  isThreeLine: true,
                ),
                const Divider(),
                if (app.launchable)
                  ListTile(
                    leading: const Icon(Icons.open_in_new_rounded),
                    title: const Text('Abrir'),
                    onTap: () => run(() => launchApp(app.package)),
                  ),
                ListTile(
                  leading: const Icon(Icons.save_alt_rounded),
                  title: const Text('Backup do APK'),
                  subtitle: Text(
                    app.splits.isEmpty
                        ? 'Salva em ${AppState.instance.friendlyPath(appBackupPath())}'
                        : 'App em partes: salva um .apks',
                  ),
                  onTap: () => run(() => _backup(app)),
                ),
                ListTile(
                  leading: const Icon(Icons.share_rounded),
                  title: const Text('Compartilhar APK'),
                  onTap: () => run(() => _backup(app, share: true)),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('Detalhes no sistema'),
                  subtitle: const Text('Permissões, armazenamento, forçar parada'),
                  onTap: () => run(() => openAppDetails(app.package)),
                ),
                if (!app.system)
                  ListTile(
                    leading: Icon(Icons.delete_outline_rounded, color: Theme.of(ctx).colorScheme.error),
                    title: Text('Desinstalar', style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                    onTap: () => run(() => _uninstall(app)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final apps = _apps;
    final visible = apps == null ? const <AppInfo>[] : _visible;
    final total = visible.fold<int>(0, (s, a) => s + a.size);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Apps'),
        actions: [
          PopupMenuButton<Object>(
            tooltip: 'Ordenar e filtrar',
            icon: const Icon(Icons.tune_rounded),
            onSelected: (v) => setState(() => v is _AppSort ? _sort = v : _showSystem = !_showSystem),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(value: _AppSort.name, checked: _sort == _AppSort.name, child: const Text('Nome')),
              CheckedPopupMenuItem(value: _AppSort.size, checked: _sort == _AppSort.size, child: const Text('Tamanho')),
              CheckedPopupMenuItem(
                value: _AppSort.updated,
                checked: _sort == _AppSort.updated,
                child: const Text('Atualizados recentemente'),
              ),
              const PopupMenuDivider(),
              CheckedPopupMenuItem(value: 'system', checked: _showSystem, child: const Text('Mostrar apps do sistema')),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Buscar apps',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
              onChanged: (q) => setState(() => _query = q),
            ),
          ),
        ),
      ),
      body: _error != null
          ? EmptyState(icon: Icons.apps_rounded, title: 'Não foi possível listar os apps', message: _error)
          : apps == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 32),
                itemCount: visible.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                      child: Text(
                        '${plural(visible.length, 'app', 'apps')} • ${formatBytes(total)} em APKs',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    );
                  }
                  final a = visible[i - 1];
                  return ListTile(
                    leading: _AppIcon(a.package),
                    title: Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      '${a.version.isEmpty ? a.package : (RegExp(r'^\d').hasMatch(a.version) ? 'v${a.version}' : a.version)} • ${formatBytes(a.size)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: a.system
                        ? Chip(
                            label: const Text('Sistema'),
                            visualDensity: VisualDensity.compact,
                            side: BorderSide.none,
                          )
                        : null,
                    onTap: () => _actions(a),
                  );
                },
              ),
            ),
    );
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon(this.package, {this.size = 44});
  final String package;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: FutureBuilder<Uint8List?>(
      future: appIcon(package),
      builder: (_, snap) => snap.data == null
          ? Icon(Icons.android_rounded, color: Theme.of(context).colorScheme.outline)
          : Image.memory(snap.data!, gaplessPlayback: true),
    ),
  );
}
