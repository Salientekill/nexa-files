import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/installed_apk.dart';
import '../../core/storage_index_service.dart';
import '../../core/trash.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../tools/downloader_page.dart' show downloadDir;
import '../trash_actions.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';

/// Depois de instalar um app, pergunta o que fazer com o .apk que ficou. Sem isso, ele não aparece.
class InstalledApkCard extends StatefulWidget {
  const InstalledApkCard({super.key, @visibleForTesting this.dir});
  final String? dir;

  @override
  State<InstalledApkCard> createState() => _InstalledApkCardState();
}

class _InstalledApkCardState extends State<InstalledApkCard> {
  List<InstalledApk> _found = const [];
  late final AppLifecycleListener _life;
  bool? _onScreen;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: _look); // voltou do instalador do Android
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = TickerMode.valuesOf(context).enabled;
    if (now && _onScreen != true) _look();
    _onScreen = now;
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    if (widget.dir == null && !Platform.isAndroid) return;
    try {
      final found = await leftoverApks(widget.dir ?? downloadDir(), hidden: AppState.instance.hiddenPaths);
      if (mounted) setState(() => _found = found);
    } on PlatformException catch (e) {
      debugPrint('APK instalado: $e'); // é só uma pergunta: sem ela o app segue igual
    } on MissingPluginException {
      // testes
    }
  }

  Future<void> _remove(InstalledApk apk) async {
    final app = AppState.instance, l = context.l10n, toTrash = app.settings.useTrash;
    setState(() => _found = [..._found]..remove(apk));
    TrashItem? item;
    try {
      toTrash ? item = await app.trash.moveToTrash(apk.path) : await deletePermanently(apk.path);
    } on FileSystemException catch (e) {
      if (mounted) showSnack(context, describeError(e));
      return;
    }
    StorageIndexService.instance.markDirty([apk.path]);
    BrowserController.instance.refresh();
    if (!mounted) return;
    showSnack(
      context,
      toTrash ? l.browserMovedToTrash(1) : l.browserDeletedCount(1),
      action: item == null ? null : (l.viewerUndo, () => restoreFlow(context, [item!], quiet: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final apk = _found.where((a) => !app.keptApks.contains(apkKey(a))).firstOrNull;
    if (apk == null) return const SizedBox.shrink();
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              FileIcon(path: apk.path, isDir: false, size: 40),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.apkInstalledTitle(apk.label), style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      l.apkInstalledBody(formatBytes(apk.size)),
                      style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          onPressed: () => _remove(apk),
                          child: Text(app.settings.useTrash ? l.apkToTrash : l.apkDelete),
                        ),
                        TextButton(onPressed: () => setState(() => app.keepApk(apkKey(apk))), child: Text(l.apkKeep)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
