import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../core/app_state.dart';
import '../core/auto_clean.dart';
import '../core/auto_clean_scheduler.dart';
import '../core/format.dart';
import '../core/fs.dart';
import '../core/perf_log.dart';
import '../core/file_kinds.dart';
import '../l10n/l10n.dart';
import 'app_lock.dart';
import 'update_prompt.dart';
import 'settings_sections.dart';
import 'home/hub_tools.dart';
import 'widgets/file_picker_page.dart';
import 'widgets/common.dart';
import 'widgets/theme_picker.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final s = app.settings;
        final l = context.l10n;
        return Scaffold(
          appBar: AppBar(title: Text(l.settings)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              SectionHeader(l.settingsSectionAppearance),
              ThemePicker(settings: s),
              const SizedBox(height: 12),
              LanguageSection(s),
              SectionHeader(l.settingsSectionDisplay),
              DisplaySection(s),
              SectionHeader(l.settingsSectionFolders),
              FoldersSection(s),
              SectionHeader(l.settingsSectionVideoPlayer),
              PlayerSection(s),
              SectionHeader(l.settingsSectionArchives),
              ArchiveSection(s),
              SectionHeader(l.settingsSectionTextEditor),
              EditorSection(s),
              SectionHeader(l.settingsSectionNetwork),
              NetworkSection(s),
              if (Platform.isAndroid) ...[SectionHeader(l.settingsSectionApps), AppsSection(s)],
              SectionHeader(l.settingsSectionSecurity),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: IconBadge(Icons.delete_outline_rounded, toolColor('trash'), size: 36),
                      title: Text(l.settingsUseTrash),
                      subtitle: Text(l.settingsUseTrashHint),
                      value: s.useTrash,
                      onChanged: (v) => app.updateSettings(s.copyWith(useTrash: v)),
                    ),
                    SwitchListTile(
                      secondary: IconBadge(Icons.fingerprint_rounded, toolColor('vault'), size: 36),
                      title: Text(l.settingsAppLock),
                      subtitle: Text(l.settingsAppLockHint),
                      value: s.appLock,
                      onChanged: (v) async {
                        // Liga só depois de confirmar que a pessoa consegue desbloquear.
                        if (v && !await authenticateDevice(l.settingsAppLockConfirmReason)) {
                          if (context.mounted) showSnack(context, l.settingsAppLockNoCredential);
                          return;
                        }
                        app.updateSettings(app.settings.copyWith(appLock: v));
                      },
                    ),
                    SwitchListTile(
                      secondary: IconBadge(Icons.lock_person_rounded, toolColor('cloud'), size: 36),
                      title: Text(l.settingsLockServers),
                      subtitle: Text(l.settingsLockServersHint),
                      value: s.lockServers,
                      onChanged: (v) => app.updateSettings(s.copyWith(lockServers: v)),
                    ),
                  ],
                ),
              ),
              SectionHeader(l.settingsSectionCleanup),
              Card(
                child: Column(
                  children: [
                    _AutoCleanTile(days: s.autoCleanDays, trashDays: s.trashDays),
                    CleanupTiles(s),
                  ],
                ),
              ),
              SectionHeader(l.settingsSectionBackup),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: IconBadge(Icons.save_alt_rounded, toolColor('backup'), size: 36),
                      title: Text(l.settingsExportSettings),
                      subtitle: Text(l.settingsExportSettingsHint),
                      onTap: () => _exportSettings(context),
                    ),
                    ListTile(
                      leading: const IconBadge(Icons.settings_backup_restore_rounded, Color(0xFF0277BD), size: 36),
                      title: Text(l.settingsImportSettings),
                      onTap: () => _importSettings(context),
                    ),
                    ListTile(
                      leading: const IconBadge(Icons.restart_alt_rounded, Color(0xFF757575), size: 36),
                      title: Text(l.settingsRestoreDefaults),
                      subtitle: Text(l.settingsRestoreDefaultsHint),
                      onTap: () => restoreDefaultSettings(context),
                    ),
                  ],
                ),
              ),
              SectionHeader(l.settingsSectionAbout),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: Image.asset('assets/icon/logo.png', width: 36, height: 36),
                      ),
                      title: FutureBuilder<PackageInfo>(
                        future: PackageInfo.fromPlatform(),
                        builder: (_, snap) => Text(l.settingsAboutVersion(snap.data?.version ?? '')),
                      ),
                      subtitle: Text(l.settingsAboutLegal),
                    ),
                    SwitchListTile(
                      secondary: const IconBadge(Icons.system_update_rounded, Color(0xFF3D8BFD), size: 36),
                      title: Text(l.settingsCheckUpdates),
                      subtitle: Text(l.settingsCheckUpdatesHint),
                      value: s.checkUpdates,
                      onChanged: (v) => app.updateSettings(app.settings.copyWith(checkUpdates: v)),
                    ),
                    ListTile(
                      leading: const IconBadge(Icons.gavel_rounded, Color(0xFF546E7A), size: 36),
                      title: Text(l.settingsLicenses),
                      onTap: () => showLicensePage(context: context, applicationName: 'Nexa Files'),
                    ),
                    ListTile(
                      leading: const IconBadge(Icons.refresh_rounded, Color(0xFF0277BD), size: 36),
                      title: Text(l.settingsCheckUpdatesNow),
                      onTap: () => checkForUpdates(context, manual: true),
                    ),
                    ListTile(
                      leading: const IconBadge(Icons.bug_report_rounded, Color(0xFF6D4C41), size: 36),
                      title: Text(l.settingsExportDiagnostics),
                      subtitle: Text(l.settingsExportDiagnosticsHint),
                      onTap: () => _exportDiagnostics(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> _exportDiagnostics(BuildContext context) async {
  try {
    final info = await PackageInfo.fromPlatform();
    final dest = Platform.isAndroid ? joinPath(primaryRoot(), 'Download') : (await getDownloadsDirectory())?.path;
    if (dest == null) throw FileSystemException(currentL10n.settingsNoDownloadFolder);
    final path = await PerfLog.instance.export(
      dest,
      header:
          'Versão ${info.version}+${info.buildNumber} • ${Platform.operatingSystem} ${Platform.operatingSystemVersion} • '
          '${Platform.numberOfProcessors} núcleos',
    );
    if (!context.mounted) return;
    showSnack(context, context.l10n.settingsDiagnosticsSaved(AppState.instance.friendlyPath(path)));
  } on Exception catch (e) {
    if (context.mounted) showSnack(context, context.l10n.settingsDiagnosticsFailed('$e'));
  }
}

/// Limpa miniaturas, cache e itens com mais de 30 dias na lixeira, sozinha, de tempos em tempos.
class _AutoCleanTile extends StatefulWidget {
  const _AutoCleanTile({required this.days, required this.trashDays});
  final int days, trashDays;

  @override
  State<_AutoCleanTile> createState() => _AutoCleanTileState();
}

class _AutoCleanTileState extends State<_AutoCleanTile> {
  AutoCleanResult? _last;

  @override
  void initState() {
    super.initState();
    autoCleanLog().then(readAutoCleanLog).then((r) => mounted ? setState(() => _last = r) : null);
  }

  Future<void> _set(int days) async {
    final app = AppState.instance;
    app.updateSettings(app.settings.copyWith(autoCleanDays: days));
    try {
      await applyAutoClean(days);
    } on Object catch (e) {
      if (mounted) showSnack(context, context.l10n.settingsAutoCleanScheduleFailed('$e'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _last;
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.settingsAutoCleanHint(widget.trashDays)),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, label: Text(l.settingsAutoCleanOff)),
              ButtonSegment(value: 1, label: Text(l.settingsAutoCleanDaily)),
              ButtonSegment(value: 7, label: Text(l.settingsAutoCleanWeekly)),
              ButtonSegment(value: 30, label: Text(l.settingsAutoCleanMonthly)),
            ],
            selected: {widget.days},
            showSelectedIcon: false,
            onSelectionChanged: (v) => _set(v.first),
          ),
          if (last != null) ...[
            const SizedBox(height: 8),
            Text(
              l.settingsAutoCleanLast(formatDate(last.at), formatBytes(last.freed), l.nItems(last.files)),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (!Platform.isAndroid && widget.days > 0) ...[
            const SizedBox(height: 4),
            Text(l.settingsAutoCleanWindowsNote, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

Future<void> _exportSettings(BuildContext context) async {
  final app = AppState.instance;
  try {
    final dir = joinPath(app.home, 'Download');
    await Directory(dir).create(recursive: true);
    final path = await uniquePath(dir, 'Nexa Files configurações.json');
    await File(path).writeAsString(app.exportJson());
    if (context.mounted) showSnack(context, context.l10n.settingsSavedTo(app.friendlyPath(path)));
  } on FileSystemException catch (e) {
    if (context.mounted) showSnack(context, context.l10n.settingsSaveFailed(e.message));
  }
}

Future<void> _importSettings(BuildContext context) async {
  final picked = await pickFiles(context, FileKind.code, exts: const {'json'}, title: context.l10n.settingsPickBackup);
  if (picked == null || picked.isEmpty || !context.mounted) return;
  try {
    AppState.instance.importJson(await File(picked.first).readAsString());
    if (context.mounted) showSnack(context, context.l10n.settingsRestored);
  } on Object catch (e) {
    if (context.mounted) showSnack(context, e is FormatException ? e.message : context.l10n.settingsInvalidFile);
  }
}
