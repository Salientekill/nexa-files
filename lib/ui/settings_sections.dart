import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/app_state.dart';
import '../core/apps.dart' show appBackupPath;
import '../core/archive_multi.dart' show PackFormat, PackLevel;
import '../core/auto_clean_scheduler.dart';
import '../core/format.dart';
import '../core/resume_store.dart';
import '../network/server_passwords.dart';
import 'app_lock.dart' show authenticateDevice;
import 'hidden_items_page.dart';
import 'home/hub_tools.dart';
import 'network/nearby_page.dart';
import 'tools/downloader_page.dart';
import 'viewers/subtitle_style.dart';
import 'viewers/video_controls.dart' show playbackSpeeds;
import 'widgets/common.dart';
import 'widgets/folder_picker_page.dart';
import '../l10n/l10n.dart';
import 'widgets/error_text.dart';
import 'widgets/line_icon.dart';

// Seções da tela de Configurações. Cada opção aqui muda algo de verdade em outra parte do app.

AppState get _app => AppState.instance;

void _set(Settings s) => _app.updateSettings(s);

class DisplaySection extends StatelessWidget {
  const DisplaySection(this.s, {super.key});
  final Settings s;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        SwitchListTile(
          secondary: const IconBadge(Icons.visibility_rounded, Color(0xFF5B6BE8), size: 36),
          title: Text(context.l10n.settingsShowHidden),
          subtitle: Text(context.l10n.settingsShowHiddenHint),
          value: s.showHidden,
          onChanged: (v) => _set(s.copyWith(showHidden: v)),
        ),
        ListTile(
          leading: const IconBadge(Icons.visibility_off_rounded, Color(0xFF546E7A), size: 36),
          title: Text(context.l10n.settingsHiddenItems),
          subtitle: Text(
            _app.hiddenPaths.isEmpty
                ? context.l10n.settingsHiddenItemsEmpty
                : context.l10n.settingsHiddenItemsCount(_app.hiddenPaths.length),
          ),
          trailing: const LineIcon(Icons.chevron_right_rounded),
          onTap: () async {
            final nav = Navigator.of(context);
            // Com o bloqueio do app ligado, a lista do que foi escondido também pede a digital/PIN.
            if (_app.settings.appLock && !await authenticateDevice(context.l10n.settingsHiddenItemsAuthReason)) return;
            nav.push(MaterialPageRoute<void>(builder: (_) => const HiddenItemsPage()));
          },
        ),
        SwitchListTile(
          secondary: IconBadge(Icons.image_rounded, toolColor('gif'), size: 36),
          title: Text(context.l10n.settingsThumbnails),
          subtitle: Text(context.l10n.settingsThumbnailsHint),
          value: s.thumbnails,
          onChanged: (v) => _set(s.copyWith(thumbnails: v)),
        ),
        if (Platform.isAndroid)
          SwitchListTile(
            secondary: IconBadge(Icons.folder_special_rounded, toolColor('apps'), size: 36),
            title: Text(context.l10n.settingsFolderAppIcons),
            subtitle: Text(context.l10n.settingsFolderAppIconsHint),
            value: s.folderAppIcons,
            onChanged: (v) => _set(s.copyWith(folderAppIcons: v)),
          ),
        SwitchListTile(
          secondary: IconBadge(Icons.format_list_numbered_rounded, toolColor('recent'), size: 36),
          title: Text(context.l10n.settingsFolderCounts),
          subtitle: Text(context.l10n.settingsFolderCountsHint),
          value: s.folderCounts,
          onChanged: (v) => _set(s.copyWith(folderCounts: v)),
        ),
        SwitchListTile(
          secondary: IconBadge(Icons.history_rounded, toolColor('recent'), size: 36),
          title: Text(context.l10n.settingsSearchHistory),
          subtitle: Text(context.l10n.settingsSearchHistoryHint),
          value: s.searchHistory,
          onChanged: (v) {
            if (!v) AppState.instance.clearSearches();
            _set(s.copyWith(searchHistory: v));
          },
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.lightbulb_outline_rounded, Color(0xFFF59E0B), size: 36),
          title: Text(context.l10n.tipsTitle),
          subtitle: Text(context.l10n.tipsHint),
          value: s.tips,
          onChanged: (v) => _set(s.copyWith(tips: v)),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.usb_rounded, Color(0xFF00897B), size: 36),
          title: Text(context.l10n.settingsVolumeAlerts),
          subtitle: Text(context.l10n.settingsVolumeAlertsHint),
          value: s.volumeAlerts,
          onChanged: (v) => _set(s.copyWith(volumeAlerts: v)),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.hide_image_rounded, Color(0xFF546E7A), size: 36),
          title: Text(context.l10n.settingsRespectNomedia),
          subtitle: Text(context.l10n.settingsRespectNomediaHint),
          value: s.respectNomedia,
          onChanged: (v) => _set(s.copyWith(respectNomedia: v)),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.emoji_emotions_rounded, Color(0xFFF9A825), size: 36),
          title: Text(context.l10n.settingsHideStickers),
          subtitle: Text(context.l10n.settingsHideStickersHint),
          value: s.hideStickers,
          onChanged: (v) => _set(s.copyWith(hideStickers: v)),
        ),
      ],
    ),
  );
}

class FoldersSection extends StatelessWidget {
  const FoldersSection(this.s, {super.key});
  final Settings s;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        _FolderTile(
          icon: Icons.home_rounded,
          color: toolColor('windows'),
          title: context.l10n.settingsHomeDir,
          value: s.homeDir,
          effective: _app.startDir,
          apply: (p) => s.copyWith(homeDir: p),
        ),
        _FolderTile(
          icon: Icons.download_rounded,
          color: toolColor('downloader'),
          title: context.l10n.settingsDownloadDir,
          value: s.downloadDir,
          effective: downloadDir(),
          apply: (p) => s.copyWith(downloadDir: p),
        ),
        _FolderTile(
          icon: Icons.move_to_inbox_rounded,
          color: toolColor('send'),
          title: context.l10n.settingsReceiveDir,
          value: s.receiveDir,
          effective: nearbySaveDir(),
          apply: (p) => s.copyWith(receiveDir: p),
        ),
      ],
    ),
  );
}

/// Toca para escolher a pasta; o botão de desfazer volta ao padrão.
class _FolderTile extends StatelessWidget {
  const _FolderTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.effective,
    required this.apply,
  });
  final IconData icon;
  final Color color;
  final String title, value, effective;
  final Settings Function(String) apply;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: IconBadge(icon, color, size: 36),
    title: Text(title),
    subtitle: Text(
      value.isEmpty ? context.l10n.settingsFolderDefault(_app.friendlyPath(effective)) : _app.friendlyPath(effective),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: value.isEmpty
        ? null
        : IconButton(
            tooltip: context.l10n.settingsResetToDefault,
            icon: const LineIcon(Icons.restart_alt_rounded),
            onPressed: () => _set(apply('')),
          ),
    onTap: () async {
      final picked = await pickFolder(context, title: title, start: effective, ok: context.l10n.settingsUseThisFolder);
      if (picked != null) _set(apply(picked));
    },
  );
}

class PlayerSection extends StatelessWidget {
  const PlayerSection(this.s, {super.key});
  final Settings s;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        SwitchListTile(
          secondary: IconBadge(Icons.history_rounded, toolColor('cast'), size: 36),
          title: Text(context.l10n.settingsResumePlayback),
          subtitle: Text(context.l10n.settingsResumePlaybackHint),
          value: s.resumePlayback,
          onChanged: (v) => _set(s.copyWith(resumePlayback: v)),
        ),
        if (Platform.isAndroid)
          SwitchListTile(
            secondary: const IconBadge(Icons.memory_rounded, Color(0xFF6D4C41), size: 36),
            title: Text(context.l10n.settingsHwDecoder),
            subtitle: Text(context.l10n.settingsHwDecoderHint),
            value: s.hwDecoder,
            onChanged: (v) => _set(s.copyWith(hwDecoder: v)),
          ),
        if (Platform.isAndroid)
          SwitchListTile(
            secondary: const IconBadge(Icons.headphones_rounded, Color(0xFF8E24AA), size: 36),
            title: Text(context.l10n.settingsPlayInBackground),
            subtitle: Text(context.l10n.settingsPlayInBackgroundHint),
            value: s.playInBackground,
            onChanged: (v) => _set(s.copyWith(playInBackground: v)),
          ),
        ListTile(
          leading: const IconBadge(Icons.subtitles_rounded, Color(0xFFF9A825), size: 36),
          title: Text(context.l10n.settingsSubtitles),
          subtitle: Text(
            s.subtitleBack > 0
                ? context.l10n.settingsSubtitlesSummaryBox((s.subtitleScale * 100).round())
                : context.l10n.settingsSubtitlesSummary((s.subtitleScale * 100).round()),
          ),
          onTap: () => showSubtitleStyleSheet(context),
        ),
        ListTile(
          leading: const IconBadge(Icons.speed_rounded, Color(0xFF00897B), size: 36),
          title: Text(context.l10n.settingsDefaultSpeed),
          subtitle: Text(context.l10n.settingsDefaultSpeedHint),
          trailing: _Choice<double>(
            value: s.defaultSpeed,
            options: playbackSpeeds,
            label: (v) => '${v}x',
            onChanged: (v) => _set(s.copyWith(defaultSpeed: v)),
          ),
        ),
        ListTile(
          leading: const IconBadge(Icons.fast_forward_rounded, Color(0xFF3949AB), size: 36),
          title: Text(context.l10n.settingsDoubleTapSeek),
          subtitle: Text(context.l10n.settingsDoubleTapSeekHint),
          trailing: _Choice<int>(
            value: s.doubleTapSeek,
            options: const [5, 10, 15, 30],
            label: (v) => '$v s',
            onChanged: (v) => _set(s.copyWith(doubleTapSeek: v)),
          ),
        ),
        ListTile(
          leading: const IconBadge(Icons.playlist_play_rounded, Color(0xFFE53935), size: 36),
          title: Text(context.l10n.settingsVideoEnd),
          trailing: _Choice<VideoEndAction>(
            value: s.videoEnd,
            options: VideoEndAction.values,
            label: (v) => v.label,
            onChanged: (v) => _set(s.copyWith(videoEnd: v)),
          ),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.swipe_vertical_rounded, Color(0xFFFB8C00), size: 36),
          title: Text(context.l10n.settingsPlayerGestures),
          subtitle: Text(context.l10n.settingsPlayerGesturesHint),
          value: s.playerGestures,
          onChanged: (v) => _set(s.copyWith(playerGestures: v)),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.screen_rotation_rounded, Color(0xFF5E35B1), size: 36),
          title: Text(context.l10n.settingsOpenLandscape),
          subtitle: Text(context.l10n.settingsOpenLandscapeHint),
          value: s.openLandscape,
          onChanged: (v) => _set(s.copyWith(openLandscape: v)),
        ),
        if (Platform.isAndroid)
          SwitchListTile(
            secondary: const IconBadge(Icons.headset_off_rounded, Color(0xFF6D4C41), size: 36),
            title: Text(context.l10n.settingsPauseOnNoisy),
            subtitle: Text(context.l10n.settingsPauseOnNoisyHint),
            value: s.pauseOnNoisy,
            onChanged: (v) => _set(s.copyWith(pauseOnNoisy: v)),
          ),
      ],
    ),
  );
}

/// Idioma do app; os nomes dos idiomas ficam na própria língua para quem não entende a atual achar o seu.
class LanguageSection extends StatelessWidget {
  const LanguageSection(this.s, {super.key});
  final Settings s;

  static const _names = {'': '', 'pt': 'Português (Brasil)', 'en': 'English'};

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: IconBadge(Icons.translate_rounded, toolColor('settings'), size: 36),
      title: Text(context.l10n.settingsLanguage),
      subtitle: s.language.isEmpty ? Text(context.l10n.settingsLanguageAutoHint) : null,
      trailing: _Choice<String>(
        value: s.language,
        options: _names.keys.toList(),
        label: (v) => v.isEmpty ? context.l10n.settingsLanguageAuto : _names[v]!,
        onChanged: (v) => AppState.instance.updateSettings(s.copyWith(language: v)),
      ),
    ),
  );
}

/// Lista suspensa compacta no fim da linha, como "Dias na lixeira".
class _Choice<T> extends StatelessWidget {
  const _Choice({required this.value, required this.options, required this.label, required this.onChanged});
  final T value;
  final List<T> options;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    // Ocupa só a opção atual; o DropdownButton reservava a largura da mais comprida e espremia o título.
    initialValue: value,
    tooltip: '',
    position: PopupMenuPosition.under,
    onSelected: onChanged,
    itemBuilder: (_) => [for (final o in options) PopupMenuItem(value: o, child: Text(label(o)))],
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: 48, maxWidth: MediaQuery.sizeOf(context).width * 0.45),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(label(value), style: Theme.of(context).textTheme.titleMedium)),
          const Icon(Icons.arrow_drop_down),
        ],
      ),
    ),
  );
}

class ArchiveSection extends StatelessWidget {
  const ArchiveSection(this.s, {super.key});
  final Settings s;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(Icons.folder_zip_rounded, toolColor('zip'), size: 36),
              const SizedBox(width: 16),
              Expanded(child: Text(context.l10n.settingsDefaultPackFormat)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<PackFormat>(
              segments: [for (final f in PackFormat.values) ButtonSegment(value: f, label: Text(f.label))],
              selected: {s.packFormat},
              showSelectedIcon: false,
              onSelectionChanged: (v) => _set(s.copyWith(packFormat: v.first)),
            ),
          ),
          const SizedBox(height: 16),
          Text(context.l10n.settingsDefaultZipLevel),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<PackLevel>(
              segments: [for (final l in PackLevel.values) ButtonSegment(value: l, label: Text(l.label))],
              selected: {s.packLevel},
              showSelectedIcon: false,
              onSelectionChanged: (v) => _set(s.copyWith(packLevel: v.first)),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Gerenciador de apps (Android): o que acontece ao desinstalar.
class AppsSection extends StatelessWidget {
  const AppsSection(this.s, {super.key});
  final Settings s;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        SwitchListTile(
          secondary: IconBadge(Icons.save_alt_rounded, toolColor('backup'), size: 36),
          title: Text(context.l10n.settingsBackupBeforeUninstall),
          subtitle: Text(context.l10n.settingsBackupBeforeUninstallHint),
          value: s.backupBeforeUninstall,
          onChanged: (v) => _set(s.copyWith(backupBeforeUninstall: v)),
        ),
        _FolderTile(
          icon: Icons.inventory_2_rounded,
          color: toolColor('apps'),
          title: context.l10n.settingsAppBackupDir,
          value: s.appBackupDir,
          effective: appBackupPath(),
          apply: (p) => s.copyWith(appBackupDir: p),
        ),
        SwitchListTile(
          secondary: IconBadge(Icons.cleaning_services_rounded, toolColor('clean'), size: 36),
          title: Text(context.l10n.settingsOfferCleanAppFolders),
          subtitle: Text(context.l10n.settingsOfferCleanAppFoldersHint),
          value: s.offerCleanAppFolders,
          onChanged: (v) => _set(s.copyWith(offerCleanAppFolders: v)),
        ),
      ],
    ),
  );
}

/// Valores com que o editor de texto abre; o menu do editor muda só o arquivo aberto.
class EditorSection extends StatelessWidget {
  const EditorSection(this.s, {super.key});
  final Settings s;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        ListTile(
          leading: IconBadge(Icons.format_size_rounded, toolColor('editor'), size: 36),
          title: Text(context.l10n.settingsEditorFontSize),
          trailing: _Choice<int>(
            value: s.editorFontSize,
            options: const [12, 14, 16, 18, 20],
            label: (v) => '$v',
            onChanged: (v) => _set(s.copyWith(editorFontSize: v)),
          ),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.wrap_text_rounded, Color(0xFF00897B), size: 36),
          title: Text(context.l10n.settingsEditorWrap),
          subtitle: Text(context.l10n.settingsEditorWrapHint),
          value: s.editorWrap,
          onChanged: (v) => _set(s.copyWith(editorWrap: v)),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.format_list_numbered_rounded, Color(0xFF5E35B1), size: 36),
          title: Text(context.l10n.settingsEditorLineNumbers),
          value: s.editorLineNumbers,
          onChanged: (v) => _set(s.copyWith(editorLineNumbers: v)),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.save_as_rounded, Color(0xFF3D8BFD), size: 36),
          title: Text(context.l10n.settingsEditorAutoSave),
          subtitle: Text(context.l10n.settingsEditorAutoSaveHint),
          value: s.editorAutoSave,
          onChanged: (v) => _set(s.copyWith(editorAutoSave: v)),
        ),
      ],
    ),
  );
}

/// Servidor FTP deste aparelho e edição de arquivos remotos.
class NetworkSection extends StatelessWidget {
  const NetworkSection(this.s, {super.key});
  final Settings s;

  Future<void> _pickPort(BuildContext context) async {
    final text = await promptText(
      context,
      context.l10n.settingsFtpPort,
      initial: s.ftpPort == 0 ? '' : '${s.ftpPort}',
      label: context.l10n.settingsFtpPortLabel,
      validate: (t) {
        final v = t.trim();
        if (v.isEmpty) return null;
        final n = int.tryParse(v);
        return n == null || n != clampFtpPort(n) ? context.l10n.settingsFtpPortInvalid : null;
      },
    );
    if (text == null) return;
    _set(_app.settings.copyWith(ftpPort: text.isEmpty ? 0 : int.parse(text)));
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        ListTile(
          leading: IconBadge(Icons.dns_rounded, toolColor('pc'), size: 36),
          title: Text(context.l10n.settingsFtpPort),
          subtitle: Text(s.ftpPort == 0 ? context.l10n.settingsFtpPortAuto : '${s.ftpPort}'),
          trailing: s.ftpPort == 0
              ? null
              : IconButton(
                  tooltip: context.l10n.settingsFtpPortReset,
                  icon: const LineIcon(Icons.restart_alt_rounded),
                  onPressed: () => _set(s.copyWith(ftpPort: 0)),
                ),
          onTap: () => _pickPort(context),
        ),
        const _FtpPasswordTile(),
        SwitchListTile(
          secondary: IconBadge(Icons.cloud_sync_rounded, toolColor('cloud'), size: 36),
          title: Text(context.l10n.settingsSyncEdited),
          subtitle: Text(context.l10n.settingsSyncEditedHint),
          value: s.syncEdited,
          onChanged: (v) => _set(s.copyWith(syncEdited: v)),
        ),
      ],
    ),
  );
}

/// A senha fica no cofre do sistema (como as dos servidores), nunca no settings.json.
class _FtpPasswordTile extends StatefulWidget {
  const _FtpPasswordTile();

  @override
  State<_FtpPasswordTile> createState() => _FtpPasswordTileState();
}

class _FtpPasswordTileState extends State<_FtpPasswordTile> {
  bool? _fixed;

  @override
  void initState() {
    super.initState();
    ServerPasswords.readFtp().then((p) => mounted ? setState(() => _fixed = p.isNotEmpty) : null);
  }

  Future<void> _save(String password) async {
    try {
      await ServerPasswords.saveFtp(password);
      if (!mounted) return;
      setState(() => _fixed = password.isNotEmpty);
      showSnack(
        context,
        password.isEmpty ? context.l10n.settingsFtpPasswordRandom : context.l10n.settingsFtpPasswordSaved,
      );
    } on Object catch (e) {
      if (mounted) showSnack(context, context.l10n.settingsFtpPasswordSaveFailed(describeError(e)));
    }
  }

  Future<void> _edit() async {
    final p = await promptText(
      context,
      context.l10n.settingsFtpPassword,
      label: context.l10n.settingsFtpPasswordLabel,
      obscure: true,
      ok: context.l10n.save,
      validate: (t) => t.trim().isNotEmpty && t.trim().length < 4 ? context.l10n.settingsFtpPasswordTooShort : null,
    );
    if (p != null) await _save(p);
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: IconBadge(Icons.password_rounded, toolColor('vault'), size: 36),
    title: Text(context.l10n.settingsFtpPassword),
    subtitle: Text(switch (_fixed) {
      null => '…',
      true => context.l10n.settingsFtpPasswordSet,
      false => context.l10n.settingsFtpPasswordNone,
    }),
    trailing: _fixed == true
        ? IconButton(
            tooltip: context.l10n.settingsFtpPasswordReset,
            icon: const LineIcon(Icons.restart_alt_rounded),
            onPressed: () => _save(''),
          )
        : null,
    onTap: _edit,
  );
}

const _trashDayOptions = [7, 15, 30, 60, 90];

/// "Limpar cache agora" e quanto tempo os itens ficam na lixeira.
class CleanupTiles extends StatelessWidget {
  const CleanupTiles(this.s, {super.key});
  final Settings s;

  Future<void> _clearNow(BuildContext context) async {
    showSnack(context, context.l10n.settingsCleaning);
    try {
      final freed = await clearCacheNow();
      if (context.mounted) showSnack(context, context.l10n.settingsFreed(formatBytes(freed)));
    } on Object catch (e) {
      if (context.mounted) showSnack(context, context.l10n.settingsCleanFailed(describeError(e)));
    }
  }

  Future<void> _setTrashDays(BuildContext context, int days) async {
    _set(s.copyWith(trashDays: days));
    try {
      // A limpeza agendada recebe os dias na hora de agendar: reagenda com o valor novo.
      if (s.autoCleanDays > 0) await applyAutoClean(s.autoCleanDays);
    } on Object catch (e) {
      if (context.mounted) showSnack(context, context.l10n.settingsRescheduleFailed(describeError(e)));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        leading: IconBadge(Icons.cleaning_services_rounded, toolColor('clean'), size: 36),
        title: Text(context.l10n.settingsClearCache),
        subtitle: Text(context.l10n.settingsClearCacheHint),
        onTap: () => _clearNow(context),
      ),
      if (Platform.isAndroid)
        SwitchListTile(
          secondary: const IconBadge(Icons.sd_card_alert_rounded, Color(0xFFE5484D), size: 36),
          title: Text(context.l10n.spaceNotice),
          subtitle: Text(context.l10n.spaceNoticeHint),
          value: s.spaceNotice,
          onChanged: (on) async {
            _set(s.copyWith(spaceNotice: on));
            if (on) await Permission.notification.request();
          },
        ),
      ListTile(
        leading: IconBadge(Icons.auto_delete_rounded, toolColor('trash'), size: 36),
        title: Text(context.l10n.settingsTrashDays),
        subtitle: Text(context.l10n.settingsTrashDaysHint),
        trailing: DropdownButton<int>(
          value: _trashDayOptions.contains(s.trashDays) ? s.trashDays : null,
          hint: Text('${s.trashDays}'),
          underline: const SizedBox.shrink(),
          items: [for (final d in _trashDayOptions) DropdownMenuItem(value: d, child: Text(context.l10n.nDays(d)))],
          onChanged: (d) => d == null ? null : _setTrashDays(context, d),
        ),
      ),
      ListTile(
        leading: IconBadge(Icons.history_toggle_off_rounded, toolColor('cast'), size: 36),
        title: Text(context.l10n.settingsClearHistory),
        subtitle: Text(context.l10n.settingsClearHistoryHint),
        onTap: () => _clearHistory(context),
      ),
    ],
  );

  Future<void> _clearHistory(BuildContext context) async {
    try {
      final n = await ResumeStore.clear();
      if (!context.mounted) return;
      showSnack(context, n == 0 ? context.l10n.settingsHistoryAlreadyEmpty : context.l10n.settingsHistoryCleared(n));
    } on Object catch (e) {
      if (context.mounted) showSnack(context, context.l10n.settingsCleanFailed(describeError(e)));
    }
  }
}

/// Volta as preferências ao padrão. O bloqueio do app fica como está (desligá-lo exige a digital);
/// favoritos, servidores e senhas não são tocados.
Future<void> restoreDefaultSettings(BuildContext context) async {
  final ok = await confirm(
    context,
    context.l10n.settingsRestoreDefaultsTitle,
    context.l10n.settingsRestoreDefaultsBody,
    ok: context.l10n.settingsRestore,
  );
  if (!ok || !context.mounted) return;
  final before = _app.settings;
  _set(const Settings().copyWith(appLock: before.appLock));
  try {
    // A limpeza automática agendada volta a "Desligada" junto com a opção.
    if (before.autoCleanDays > 0) await applyAutoClean(0);
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.settingsUnscheduleFailed(describeError(e)));
    return;
  }
  if (context.mounted) showSnack(context, context.l10n.settingsRestoredDefaults);
}
