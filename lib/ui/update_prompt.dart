import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../core/platform_bridge.dart';
import '../core/app_state.dart';
import '../core/apps.dart';
import '../core/format.dart';
import '../core/fs.dart';
import '../core/update_check.dart';
import '../l10n/l10n.dart';
import 'widgets/common.dart';
import 'widgets/error_text.dart';
import 'widgets/line_icon.dart';

Future<UpdatePrefs> _prefs() async =>
    UpdatePrefs(joinPath((await getApplicationSupportDirectory()).path, 'update_check.json'));

/// Consulta o GitHub. Na abertura do app ([manual] falso) respeita o intervalo, a chave nas
/// configurações e a versão ignorada, e falha em silêncio (sem internet não é erro para avisar).
Future<void> checkForUpdates(BuildContext context, {bool manual = false}) async {
  final prefs = await _prefs();
  // Instalador baixado há mais de um dia já foi usado (ou abandonado): não fica ocupando o cache.
  final updates = Directory(joinPath((await appTempDir()).path, 'updates'));
  if (await updates.exists()) {
    final age = DateTime.now().difference((await updates.stat()).modified);
    if (age > const Duration(days: 1)) await updates.delete(recursive: true).catchError((_) => updates);
  }
  if (!context.mounted) return;
  if (!manual && (!AppState.instance.settings.checkUpdates || !await prefs.due())) return;
  final ReleaseInfo? release;
  try {
    final current = (await PackageInfo.fromPlatform()).version;
    release = await fetchNewerRelease(current);
    await prefs.markChecked();
  } on Object catch (e) {
    if (manual && context.mounted) showSnack(context, context.l10n.uiUpdateCheckFailed(describeError(e)));
    return;
  }
  if (!context.mounted) return;
  if (release == null) {
    // Em dia: o APK de uma atualização já instalada não serve mais.
    final old = Directory(joinPath((await appTempDir()).path, 'updates'));
    if (await old.exists()) await old.delete(recursive: true).catchError((_) => old);
    if (!context.mounted) return;
    if (manual) showSnack(context, context.l10n.uiUpdateNone);
    return;
  }
  if (!manual && await prefs.skipped() == release.version) return;
  if (!context.mounted) return;
  await _offer(context, release, prefs);
}

Future<void> _offer(BuildContext context, ReleaseInfo release, UpdatePrefs prefs) async {
  final notes = releaseNotes(release.notes, Localizations.localeOf(context).languageCode);
  final choice = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const LineIcon(Icons.system_update_rounded, size: 36),
      title: Text(context.l10n.uiUpdateAvailable(release.version)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 280),
        child: SingleChildScrollView(child: Text(notes.isEmpty ? context.l10n.uiUpdateNoNotes : _plainNotes(notes))),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, 'skip'), child: Text(context.l10n.uiUpdateSkip)),
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.uiUpdateLater)),
        FilledButton(onPressed: () => Navigator.pop(ctx, 'update'), child: Text(context.l10n.uiUpdateNow)),
      ],
    ),
  );
  if (choice == 'skip') return prefs.markChecked(skip: release.version);
  if (choice != 'update' || !context.mounted) return;
  if (!Platform.isAndroid) return openUrl(release.page.toString());
  final asset = release.asset(apkAssetName()) ?? release.asset('NexaFiles-universal.apk');
  if (asset == null) return openUrl(release.page.toString());
  await _downloadAndInstall(context, release, asset);
}

/// Notas do GitHub em texto simples (sem os marcadores de Markdown mais comuns).
String _plainNotes(String md) => md
    .replaceAll(RegExp(r'^#+\s*', multiLine: true), '')
    .replaceAll(RegExp(r'^\s*[*-]\s+', multiLine: true), '• ')
    .replaceAll(RegExp(r'\*\*|`'), '')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

Future<void> _downloadAndInstall(BuildContext context, ReleaseInfo release, ReleaseAsset asset) async {
  final progress = ValueNotifier<(int, int)>((0, asset.size));
  var cancelled = false;
  final dialog = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(context.l10n.uiUpdateDownloading(release.version)),
      content: ValueListenableBuilder<(int, int)>(
        valueListenable: progress,
        builder: (_, p, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(value: p.$2 > 0 ? p.$1 / p.$2 : null),
            const SizedBox(height: 10),
            Text(context.l10n.uiProgress(formatBytes(p.$1), formatBytes(p.$2))),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            cancelled = true;
            Navigator.pop(ctx);
          },
          child: Text(context.l10n.cancel),
        ),
      ],
    ),
  );
  try {
    final dir = joinPath((await appTempDir()).path, 'updates');
    final apk = await downloadVerified(
      release,
      asset,
      dir,
      onProgress: (r, t) => progress.value = (r, t),
      cancelled: () => cancelled,
    );
    if (cancelled || !context.mounted) return;
    Navigator.of(context).pop();
    // Direto no instalador: por "abrir arquivo" o Android perguntaria com qual app, e o Nexa também abre .apk.
    try {
      await installApk(apk.path);
    } on PlatformException catch (e) {
      if (context.mounted) showSnack(context, context.l10n.uiUpdateInstallerFailed(e.message ?? e.code));
    }
  } on Object catch (e) {
    if (cancelled || !context.mounted) return;
    Navigator.of(context).pop();
    showSnack(context, context.l10n.uiUpdateDownloadFailed(describeError(e)));
  } finally {
    unawaited(dialog);
    progress.dispose();
  }
}

/// Dispara a verificação uma vez, depois que a primeira tela aparece.
class UpdateOnStart extends StatefulWidget {
  const UpdateOnStart({super.key, required this.child});
  final Widget child;

  @override
  State<UpdateOnStart> createState() => _UpdateOnStartState();
}

class _UpdateOnStartState extends State<UpdateOnStart> {
  @override
  void initState() {
    super.initState();
    // Alguns segundos depois de abrir: não disputa a rede nem a tela com o carregamento inicial.
    Future<void>.delayed(const Duration(seconds: 4), () {
      if (mounted) unawaited(checkForUpdates(context));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
