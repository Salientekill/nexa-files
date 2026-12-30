import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_state.dart';
import '../../core/app_storage.dart';
import '../../core/app_usage.dart';
import '../../core/apps.dart';
import '../../core/format.dart';
import '../../core/job_builders.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart';
import '../shell.dart';
import '../widgets/common.dart';
import 'app_backups_tab.dart';
import 'app_leftovers.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';
import '../widgets/drag_select.dart';

enum _AppSort { name, size, updated }

enum AppsView { all, unused, largest }

/// Gerenciador de apps (Android): busca, ordenação, backup do APK, compartilhar e desinstalar.
class AppsPage extends StatefulWidget {
  const AppsPage({super.key, this.show = AppsView.all});
  final AppsView show;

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
  final Set<String> _selected = {}; // pacotes marcados (seleção múltipla)
  bool _batchBusy = false;
  late var _view = widget.show;
  AppStorageAccess? _access; // o Acesso ao uso, que só "Sem uso" precisa
  List<UnusedApp>? _unused;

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
      if (_view == AppsView.unused) await _loadUnused();
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _loadUnused() async {
    final access = await appStorageAccess();
    final usage = access == AppStorageAccess.granted ? await appUsage() : null;
    final apps = _apps;
    List<UnusedApp>? unused;
    if (usage != null && apps != null) {
      var sizes = const <AppStorageInfo>[];
      try {
        sizes = await appStorageStats();
      } on Object {
        // sem o tamanho com os dados, vale o do APK
      }
      final self = (await PackageInfo.fromPlatform()).packageName;
      unused = unusedApps(apps, usage, sizes, self: self);
    }
    if (!mounted) return;
    setState(() {
      _access = usage == null && access == AppStorageAccess.granted ? AppStorageAccess.denied : access;
      _unused = unused;
    });
  }

  void _show(AppsView view) {
    setState(() {
      _view = view;
      _selected.clear();
    });
    if (view == AppsView.unused) _loadUnused().catchError(_failed);
  }

  void _failed(Object e) {
    if (mounted) setState(() => _error = describeError(e));
  }

  Future<void> _grantUsage() async {
    try {
      await openUsageAccessSettings();
    } on PlatformException catch (e) {
      if (mounted) showSnack(context, context.l10n.analysisOpenSettingsFailed('${e.message}'));
    }
  }

  List<UnusedApp> get _unusedVisible {
    final q = _query.toLowerCase();
    return [
      for (final u in _unused ?? const <UnusedApp>[])
        if (q.isEmpty || '${u.app.label} ${u.app.package}'.toLowerCase().contains(q)) u,
    ];
  }

  List<AppInfo> get _visible {
    final q = _query.toLowerCase();
    final list = _apps!
        .where((a) => (_showSystem || !a.system) && (q.isEmpty || '${a.label} ${a.package}'.toLowerCase().contains(q)))
        .toList();
    switch (_view == AppsView.largest ? _AppSort.size : _sort) {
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
  Future<bool> _backup(AppInfo app, {bool share = false, bool quiet = false}) async {
    try {
      final dir = await backupDir();
      final plan = await planBackup(app, dir);
      if (plan.parts.isNotEmpty) {
        if (!mounted) return false;
        final title = context.l10n.appsSaving(app.label);
        if (!await runJobDialog(context, title, zipJob(plan.parts, plan.target))) {
          await deletePermanently(plan.target).catchError((_) {}); // pela metade pareceria um backup bom
          return false;
        }
      }
      if (!mounted || quiet) return true;
      if (share) {
        await SharePlus.instance.share(ShareParams(files: [XFile(plan.target)]));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.appsBackupSavedTo(AppState.instance.friendlyPath(dir))),
            action: SnackBarAction(
              label: context.l10n.appsOpenFolder,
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
      if (mounted) showSnack(context, context.l10n.appsCannotSaveApk(describeError(e)));
      return false;
    }
  }

  /// Backup opcional antes, e oferta de apagar as pastas que o app deixou depois (Configurações > Apps).
  Future<void> _uninstall(AppInfo app) async {
    final s = AppState.instance.settings;
    // Sem o backup pedido, não desinstala: o APK poderia não existir mais em lugar nenhum.
    if (s.backupBeforeUninstall && !await _backup(app)) return;
    final resumed = _resumed = Completer<void>();
    uninstalledHere.add(app.package); // a oferta global de limpeza não pergunta de novo
    try {
      await uninstallApp(app.package);
    } on PlatformException catch (e) {
      _resumed = null;
      if (mounted) showSnack(context, context.l10n.appsCannotUninstall('${e.message}'));
      return;
    }
    await resumed.future; // também segura o lote: uma tela de desinstalação por vez
    if (!s.offerCleanAppFolders) return;
    // O sistema pode terminar de remover um instante depois de fechar a tela.
    for (var i = 0; i < 5 && await isAppInstalled(app.package); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
    if (await isAppInstalled(app.package) || !mounted) return; // cancelou
    final dirs = appLeftoverDirs(primaryStorage(), app.package);
    if (dirs.isEmpty || !mounted) return;
    await cleanLeftoverDirs(context, app.label, dirs);
  }

  void _toggle(AppInfo a) =>
      setState(() => _selected.contains(a.package) ? _selected.remove(a.package) : _selected.add(a.package));

  List<AppInfo> get _picked => [
    for (final a in _apps ?? const <AppInfo>[])
      if (_selected.contains(a.package)) a,
  ];

  /// Backup em lote: um aviso só no fim.
  Future<void> _batchBackup() async {
    final apps = _picked;
    setState(() => _batchBusy = true);
    var ok = 0;
    for (final a in apps) {
      if (!mounted) return;
      if (await _backup(a, quiet: true)) ok++;
    }
    if (!mounted) return;
    setState(() {
      _batchBusy = false;
      _selected.clear();
    });
    showSnack(context, context.l10n.appsBackupsSavedTo(ok, AppState.instance.friendlyPath(appBackupPath())));
  }

  /// Desinstalação em lote: o sistema pede confirmação de cada app, um por vez.
  Future<void> _batchUninstall() async {
    final apps = _picked.where((a) => !a.system).toList();
    if (apps.isEmpty) return showSnack(context, context.l10n.appsSystemCannotUninstall);
    final ok = await confirm(
      context,
      context.l10n.appsUninstallTitle(apps.length),
      context.l10n.appsUninstallBody,
      ok: context.l10n.appsUninstall,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _batchBusy = true;
      _selected.clear();
    });
    for (final a in apps) {
      if (!mounted) return;
      await _uninstall(a);
    }
    if (mounted) setState(() => _batchBusy = false);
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
                    '${app.package}\n${ctx.l10n.appsVersion(app.version)} · ${formatBytes(app.size)}'
                    '${app.splits.isNotEmpty ? ' · ${ctx.l10n.appsParts(app.splits.length + 1)}' : ''}',
                  ),
                  isThreeLine: true,
                ),
                const Divider(),
                if (app.launchable)
                  ListTile(
                    leading: const LineIcon(Icons.open_in_new_rounded),
                    title: Text(ctx.l10n.open),
                    onTap: () => run(() => launchApp(app.package)),
                  ),
                ListTile(
                  leading: const LineIcon(Icons.save_alt_rounded),
                  title: Text(ctx.l10n.appsBackupApk),
                  subtitle: Text(
                    app.splits.isEmpty
                        ? ctx.l10n.appsSavesTo(AppState.instance.friendlyPath(appBackupPath()))
                        : ctx.l10n.appsSplitHint,
                  ),
                  onTap: () => run(() => _backup(app)),
                ),
                ListTile(
                  leading: const LineIcon(Icons.share_rounded),
                  title: Text(ctx.l10n.appsShareApk),
                  onTap: () => run(() => _backup(app, share: true)),
                ),
                ListTile(
                  leading: const LineIcon(Icons.info_outline_rounded),
                  title: Text(ctx.l10n.appsSystemDetails),
                  subtitle: Text(ctx.l10n.appsSystemDetailsHint),
                  onTap: () => run(() => openAppDetails(app.package)),
                ),
                if (!app.system)
                  ListTile(
                    leading: LineIcon(Icons.delete_outline_rounded, color: Theme.of(ctx).colorScheme.error),
                    title: Text(ctx.l10n.appsUninstall, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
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
    final visible = _apps == null ? const <AppInfo>[] : _visible;
    final total = visible.fold<int>(0, (s, a) => s + a.size);
    final selecting = _selected.isNotEmpty;
    return PopScope(
      // "Voltar" com itens marcados só desmarca.
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_selected.clear);
      },
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            leading: selecting
                ? IconButton(
                    tooltip: context.l10n.appsClearSelection,
                    icon: const LineIcon(Icons.close_rounded),
                    onPressed: () => setState(_selected.clear),
                  )
                : null,
            title: Text(selecting ? context.l10n.nSelected(_selected.length) : context.l10n.appsTitle),
            actions: [
              if (_batchBusy)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              if (selecting && !_batchBusy && _view != AppsView.unused) ...[
                IconButton(
                  tooltip: context.l10n.appsBackupApks,
                  icon: const LineIcon(Icons.save_alt_rounded),
                  onPressed: _batchBackup,
                ),
                IconButton(
                  tooltip: context.l10n.appsUninstall,
                  icon: const LineIcon(Icons.delete_outline_rounded),
                  onPressed: _batchUninstall,
                ),
              ],
              if (!selecting)
                PopupMenuButton<Object>(
                  tooltip: context.l10n.appsSortFilter,
                  icon: const LineIcon(Icons.tune_rounded),
                  onSelected: (v) => setState(() => v is _AppSort ? _sort = v : _showSystem = !_showSystem),
                  itemBuilder: (_) => [
                    CheckedPopupMenuItem(
                      value: _AppSort.name,
                      checked: _sort == _AppSort.name,
                      child: Text(context.l10n.name),
                    ),
                    CheckedPopupMenuItem(
                      value: _AppSort.size,
                      checked: _sort == _AppSort.size,
                      child: Text(context.l10n.size),
                    ),
                    CheckedPopupMenuItem(
                      value: _AppSort.updated,
                      checked: _sort == _AppSort.updated,
                      child: Text(context.l10n.appsRecentlyUpdated),
                    ),
                    const PopupMenuDivider(),
                    CheckedPopupMenuItem(
                      value: 'system',
                      checked: _showSystem,
                      child: Text(context.l10n.appsShowSystem),
                    ),
                  ],
                ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(64 + kTextTabBarHeight),
              child: Column(
                children: [
                  TabBar(
                    tabs: [
                      Tab(text: context.l10n.appsTabInstalled),
                      Tab(text: context.l10n.appsTabBackups),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: context.l10n.appsSearch,
                        prefixIcon: const LineIcon(Icons.search_rounded),
                        isDense: true,
                      ),
                      onChanged: (q) => setState(() => _query = q),
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: TabBarView(
            children: [
              _installed(context, visible, total, selecting),
              AppBackupsTab(query: _query),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chips(AppLocalizations l) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
    child: Row(
      spacing: 8,
      children: [
        for (final (view, name) in [
          (AppsView.all, l.appsAll),
          (AppsView.unused, l.appsUnused),
          (AppsView.largest, l.appsLargest),
        ])
          ChoiceChip(
            label: Text(name),
            selected: view == _view,
            showCheckmark: false,
            onSelected: _batchBusy ? null : (_) => _show(view),
          ),
      ],
    ),
  );

  String _lastUse(UnusedApp u, AppLocalizations l) {
    final now = DateTime.now();
    if (u.last case final last?) {
      final months = now.difference(last).inDays ~/ 30;
      return months >= 12 ? l.appsOpenedYear : l.appsOpenedMonths(months);
    }
    return neverOpened(u, now) ? l.appsNeverOpened : l.appsNoRecord;
  }

  Widget _unusedList(AppLocalizations l) {
    if (_access == AppStorageAccess.unsupported || _access == AppStorageAccess.notAndroid) {
      return EmptyState(icon: Icons.apps_rounded, title: l.analysisUnavailableDevice);
    }
    if (_access == AppStorageAccess.denied) {
      return SingleChildScrollView(
        child: EmptyState(
          icon: Icons.hourglass_empty_rounded,
          title: l.appsUsageTitle,
          message: l.appsUsageBody,
          action: FilledButton(onPressed: _grantUsage, child: Text(l.appsUsageGrant)),
        ),
      );
    }
    if (_unused == null) return const Center(child: CircularProgressIndicator());
    final list = _unusedVisible, scheme = Theme.of(context).colorScheme;
    if (_unused!.isEmpty) {
      return EmptyState(icon: Icons.verified_rounded, title: l.appsUnusedNone, message: l.appsUnusedNoneHint);
    }
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: DragSelect<String>(
              selected: _selected,
              keyAt: (i) => i < list.length ? list[i].app.package : null,
              onChanged: (next) => setState(
                () => _selected
                  ..clear()
                  ..addAll(next),
              ),
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: list.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                      child: Text(
                        '${l.appsUnusedCount(list.length)} · ${formatBytes(list.fold<int>(0, (s, u) => s + u.size))}',
                        style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                      ),
                    );
                  }
                  final u = list[i - 1], a = u.app;
                  return DragSelectItem(
                    index: i - 1,
                    builder: (context, hold) => ListTile(
                      leading: _AppIcon(a.package),
                      title: Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(_lastUse(u, l)),
                      selected: _selected.contains(a.package),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(formatBytes(u.size), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          Checkbox(
                            semanticLabel: a.label,
                            value: _selected.contains(a.package),
                            onChanged: _batchBusy ? null : (_) => _toggle(a),
                          ),
                        ],
                      ),
                      onTap: _batchBusy ? null : () => _toggle(a),
                      onLongPress: hold,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selected.isEmpty || _batchBusy ? null : _batchBackup,
                    icon: const LineIcon(Icons.save_alt_rounded, size: 20),
                    label: Text(l.appsSaveApk),
                  ),
                ),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _selected.isEmpty || _batchBusy ? null : _batchUninstall,
                    icon: const LineIcon(Icons.delete_outline_rounded, size: 20),
                    label: Text(_selected.isEmpty ? l.appsUninstall : l.appsUninstallN(_selected.length)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _installed(BuildContext context, List<AppInfo> visible, int total, bool selecting) {
    final apps = _apps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _chips(context.l10n),
        Expanded(
          child: _view == AppsView.unused && _error == null
              ? _unusedList(context.l10n)
              : _error != null
              ? EmptyState(icon: Icons.apps_rounded, title: context.l10n.appsCannotList, message: _error)
              : apps == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: DragSelect<String>(
                    selected: _selected,
                    keyAt: (i) => i < visible.length ? visible[i].package : null,
                    onChanged: (next) => setState(
                      () => _selected
                        ..clear()
                        ..addAll(next),
                    ),
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: 32),
                      itemCount: visible.length + 1,
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                            child: Text(
                              context.l10n.appsSummary(visible.length, formatBytes(total)),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          );
                        }
                        final a = visible[i - 1];
                        return DragSelectItem(
                          index: i - 1,
                          builder: (context, hold) => ListTile(
                            leading: _AppIcon(a.package),
                            title: Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                              '${a.version.isEmpty ? a.package : (RegExp(r'^\d').hasMatch(a.version) ? 'v${a.version}' : a.version)} · ${formatBytes(a.size)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            selected: _selected.contains(a.package),
                            trailing: selecting
                                ? Checkbox(
                                    shape: const CircleBorder(),
                                    value: _selected.contains(a.package),
                                    onChanged: (_) => _toggle(a),
                                  )
                                : a.system
                                ? Chip(
                                    label: Text(context.l10n.appsSystem),
                                    visualDensity: VisualDensity.compact,
                                    side: BorderSide.none,
                                  )
                                : null,
                            onTap: () => selecting ? _toggle(a) : _actions(a),
                            onLongPress: hold,
                          ),
                        );
                      },
                    ),
                  ),
                ),
        ),
      ],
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
          ? LineIcon(Icons.android_rounded, color: Theme.of(context).colorScheme.outline)
          : Image.memory(snap.data!, gaplessPlayback: true),
    ),
  );
}
