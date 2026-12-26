import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../core/app_state.dart';
import 'text_reader/photo_index_page.dart';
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
import 'widgets/line_icon.dart';
import 'appearance_section.dart';
import 'widgets/error_text.dart';

/// Tela inicial das configurações: um tópico por linha, cada um na sua página, e a lupa para achar pelo nome.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? _query; // null: sem busca

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.instance,
    builder: (context, _) {
      final l = context.l10n;
      final muted = Theme.of(context).colorScheme.onSurfaceVariant;
      final q = _plain((_query ?? '').trim());
      final topics = [
        for (final (i, t) in _topics(l).indexed)
          if (q.isEmpty || _plain('${t.title} ${t.hint}').contains(q)) (i, t),
      ];
      return PopScope(
        canPop: _query == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _query = null);
        },
        child: Scaffold(
          appBar: AppBar(
            title: _query == null
                ? Text(l.settings)
                : TextField(
                    autofocus: true,
                    decoration: InputDecoration(hintText: l.homeSearch, filled: false, border: InputBorder.none),
                    onChanged: (v) => setState(() => _query = v),
                  ),
            actions: [
              if (_query == null)
                IconButton(
                  tooltip: l.homeSearch,
                  icon: const LineIcon(Icons.search_rounded, size: 22),
                  onPressed: () => setState(() => _query = ''),
                ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(12, 4, 12, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              for (final (i, t) in topics)
                LineRow(
                  height: 56,
                  icon: IconBadge(t.icon, t.color, size: 40),
                  title: t.title,
                  subtitle: t.hint,
                  trailing: LineIcon(Icons.chevron_right_rounded, size: 18, stroke: 2, color: muted),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _TopicPage(i))),
                ),
              if (Platform.isAndroid && (_query == null || _plain(l.photoIndexTitle).contains(_plain(_query!.trim()))))
                LineRow(
                  height: 56,
                  icon: const IconBadge(Icons.image_search_rounded, Color(0xFF0D9488), size: 40),
                  title: l.photoIndexTitle,
                  subtitle: l.photoIndexRowHint,
                  trailing: LineIcon(Icons.chevron_right_rounded, size: 18, stroke: 2, color: muted),
                  onTap: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PhotoIndexPage())),
                )
              else if (topics.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l.browserNothingFound,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Sem acentos e em minúsculas: "seguranca" acha "Segurança".
String _plain(String s) {
  const from = 'áàâãäéêèíìóôõòöúùüç', to = 'aaaaaeeeiiooooouuuc';
  return s.toLowerCase().split('').map((c) => from.contains(c) ? to[from.indexOf(c)] : c).join();
}

typedef _Body = List<Widget> Function(BuildContext context, Settings s);

/// Uma página de tópico: redesenha sozinha quando as configurações mudam, inclusive o título ao trocar de idioma.
class _TopicPage extends StatelessWidget {
  const _TopicPage(this.index);

  /// Posição em [_topics].
  final int index;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.instance,
    builder: (context, _) {
      final topic = _topics(context.l10n)[index];
      return Scaffold(
        appBar: AppBar(title: Text(topic.title)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: topic.body(context, AppState.instance.settings),
        ),
      );
    },
  );
}

List<({IconData icon, Color color, String title, String hint, _Body body})> _topics(AppLocalizations l) => [
  (
    icon: Icons.translate_rounded,
    color: const Color(0xFF3B82F6),
    title: l.settingsLanguage,
    hint: l.settingsLanguageAutoHint,
    body: (_, s) => [LanguageSection(s)],
  ),
  (
    icon: Icons.palette_rounded,
    color: const Color(0xFFA855F7),
    title: l.settingsSectionAppearance,
    hint: l.settingsTopicAppearanceHint,
    body: (_, s) => [AppearanceSection(s)],
  ),
  (
    icon: Icons.visibility_rounded,
    color: const Color(0xFF14B8A6),
    title: l.settingsSectionDisplay,
    hint: l.settingsTopicDisplayHint,
    body: (_, s) => [DisplaySection(s)],
  ),
  (
    icon: Icons.folder_rounded,
    color: const Color(0xFF1E4F8A),
    title: l.settingsSectionFolders,
    hint: l.settingsTopicFoldersHint,
    body: (_, s) => [FoldersSection(s)],
  ),
  (
    icon: Icons.play_circle_rounded,
    color: const Color(0xFF8B5CF6),
    title: l.settingsSectionVideoPlayer,
    hint: l.settingsTopicPlayerHint,
    body: (_, s) => [PlayerSection(s)],
  ),
  (
    icon: Icons.folder_zip_rounded,
    color: const Color(0xFF6366F1),
    title: l.settingsSectionArchives,
    hint: l.settingsTopicArchivesHint,
    body: (_, s) => [ArchiveSection(s)],
  ),
  (
    icon: Icons.edit_note_rounded,
    color: const Color(0xFF3B82F6),
    title: l.settingsSectionTextEditor,
    hint: l.settingsTopicEditorHint,
    body: (_, s) => [EditorSection(s)],
  ),
  (
    icon: Icons.wifi_rounded,
    color: const Color(0xFF0EA5E9),
    title: l.settingsSectionNetwork,
    hint: l.settingsTopicNetworkHint,
    body: (_, s) => [NetworkSection(s)],
  ),
  if (Platform.isAndroid)
    (
      icon: Icons.apps_rounded,
      color: const Color(0xFF10B981),
      title: l.settingsSectionApps,
      hint: l.settingsTopicAppsHint,
      body: (_, s) => [AppsSection(s)],
    ),
  (
    icon: Icons.shield_rounded,
    color: const Color(0xFFF43F5E),
    title: l.settingsSectionSecurity,
    hint: l.settingsTopicSecurityHint,
    body: _security,
  ),
  (
    icon: Icons.cleaning_services_rounded,
    color: const Color(0xFFF97316),
    title: l.settingsSectionCleanup,
    hint: l.settingsTopicCleanupHint,
    body: (_, s) => [
      Card(
        child: Column(
          children: [
            _AutoCleanTile(days: s.autoCleanDays, trashDays: s.trashDays),
            CleanupTiles(s),
          ],
        ),
      ),
    ],
  ),
  (
    icon: Icons.save_alt_rounded,
    color: const Color(0xFF64748B),
    title: l.settingsSectionBackup,
    hint: l.settingsTopicBackupHint,
    body: _backup,
  ),
  (
    icon: Icons.info_rounded,
    color: const Color(0xFF475569),
    title: l.settingsSectionAbout,
    hint: l.settingsTopicAboutHint,
    body: _about,
  ),
];

List<Widget> _security(BuildContext context, Settings s) {
  final app = AppState.instance;
  final l = context.l10n;
  return [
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
  ];
}

List<Widget> _backup(BuildContext context, Settings s) {
  final l = context.l10n;
  return [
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
  ];
}

List<Widget> _about(BuildContext context, Settings s) {
  final app = AppState.instance;
  final l = context.l10n;
  return [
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
          SwitchListTile(
            secondary: const IconBadge(Icons.developer_mode_rounded, Color(0xFF455A64), size: 36),
            title: Text(l.settingsDevMode),
            subtitle: Text(l.settingsDevModeHint),
            value: s.devMode,
            onChanged: (v) => app.updateSettings(app.settings.copyWith(devMode: v)),
          ),
          ListTile(
            leading: const IconBadge(Icons.share_rounded, Color(0xFF455A64), size: 36),
            title: Text(l.settingsShareLogs),
            subtitle: Text(s.devMode ? l.settingsShareLogsHint : l.settingsShareLogsHintOff),
            onTap: () => _shareDiagnostics(context),
          ),
        ],
      ),
    ),
  ];
}

/// Arquivo de diagnóstico (lentidão, travamentos e, com o modo desenvolvedor, o log detalhado) em [dest].
Future<String> _writeDiagnostics(String dest) async {
  final info = await PackageInfo.fromPlatform();
  return PerfLog.instance.export(
    dest,
    header:
        'Versão ${info.version}+${info.buildNumber} · ${Platform.operatingSystem} ${Platform.operatingSystemVersion} · '
        '${Platform.numberOfProcessors} núcleos',
  );
}

Future<void> _exportDiagnostics(BuildContext context) async {
  try {
    final dest = Platform.isAndroid ? joinPath(primaryRoot(), 'Download') : (await getDownloadsDirectory())?.path;
    if (dest == null) throw FileSystemException(currentL10n.settingsNoDownloadFolder);
    final path = await _writeDiagnostics(dest);
    if (!context.mounted) return;
    showSnack(context, context.l10n.settingsDiagnosticsSaved(AppState.instance.friendlyPath(path)));
  } on Exception catch (e) {
    if (context.mounted) showSnack(context, context.l10n.settingsDiagnosticsFailed(describeError(e)));
  }
}

/// Para quem não programa: manda os logs ao desenvolvedor pelo app que quiser (WhatsApp, e-mail…).
Future<void> _shareDiagnostics(BuildContext context) async {
  try {
    final path = await _writeDiagnostics(joinPath((await getTemporaryDirectory()).path, 'diag'));
    await SharePlus.instance.share(ShareParams(files: [XFile(path)], subject: 'Nexa Files — diagnóstico'));
  } on Exception catch (e) {
    if (context.mounted) showSnack(context, context.l10n.settingsDiagnosticsFailed(describeError(e)));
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
      if (mounted) showSnack(context, context.l10n.settingsAutoCleanScheduleFailed(describeError(e)));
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
