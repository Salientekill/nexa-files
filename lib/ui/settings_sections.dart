import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/archive_multi.dart' show PackFormat;
import '../core/auto_clean_scheduler.dart';
import '../core/format.dart';
import 'home/hub_tools.dart';
import 'network/nearby_page.dart';
import 'tools/downloader_page.dart';
import 'viewers/player_menu.dart';
import 'widgets/common.dart';
import 'widgets/folder_picker_page.dart';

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
        if (Platform.isAndroid)
          SwitchListTile(
            secondary: const IconBadge(Icons.palette_rounded, Color(0xFFE87BA4), size: 36),
            title: const Text('Cores do papel de parede'),
            subtitle: const Text('Material You (Android 12+)'),
            value: s.dynamicColor,
            onChanged: (v) => _set(s.copyWith(dynamicColor: v)),
          ),
        SwitchListTile(
          secondary: const IconBadge(Icons.visibility_rounded, Color(0xFF5B6BE8), size: 36),
          title: const Text('Mostrar arquivos ocultos'),
          subtitle: const Text('Itens que começam com "."'),
          value: s.showHidden,
          onChanged: (v) => _set(s.copyWith(showHidden: v)),
        ),
        SwitchListTile(
          secondary: IconBadge(Icons.image_rounded, toolColor('gif'), size: 36),
          title: const Text('Miniaturas de fotos, vídeos e APKs'),
          subtitle: const Text('Mostra a prévia no lugar do ícone'),
          value: s.thumbnails,
          onChanged: (v) => _set(s.copyWith(thumbnails: v)),
        ),
        if (Platform.isAndroid)
          SwitchListTile(
            secondary: IconBadge(Icons.folder_special_rounded, toolColor('apps'), size: 36),
            title: const Text('Ícone do app nas pastas'),
            subtitle: const Text('WhatsApp, Telegram e outras pastas criadas por apps'),
            value: s.folderAppIcons,
            onChanged: (v) => _set(s.copyWith(folderAppIcons: v)),
          ),
        SwitchListTile(
          secondary: IconBadge(Icons.format_list_numbered_rounded, toolColor('recent'), size: 36),
          title: const Text('Quantidade de itens nas pastas'),
          subtitle: const Text('Mostra "12 itens" embaixo do nome'),
          value: s.folderCounts,
          onChanged: (v) => _set(s.copyWith(folderCounts: v)),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.usb_rounded, Color(0xFF00897B), size: 36),
          title: const Text('Aviso ao conectar pendrive ou cartão'),
          subtitle: const Text('Com atalho para abrir'),
          value: s.volumeAlerts,
          onChanged: (v) => _set(s.copyWith(volumeAlerts: v)),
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
          title: 'Pasta inicial',
          value: s.homeDir,
          effective: _app.startDir,
          apply: (p) => s.copyWith(homeDir: p),
        ),
        _FolderTile(
          icon: Icons.download_rounded,
          color: toolColor('downloader'),
          title: 'Pasta de downloads',
          value: s.downloadDir,
          effective: downloadDir(),
          apply: (p) => s.copyWith(downloadDir: p),
        ),
        _FolderTile(
          icon: Icons.move_to_inbox_rounded,
          color: toolColor('send'),
          title: 'Pasta para arquivos recebidos',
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
      value.isEmpty ? '${_app.friendlyPath(effective)} (padrão)' : _app.friendlyPath(effective),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: value.isEmpty
        ? null
        : IconButton(
            tooltip: 'Voltar ao padrão',
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: () => _set(apply('')),
          ),
    onTap: () async {
      final picked = await pickFolder(context, title: title, start: effective, ok: 'Usar esta pasta');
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
          title: const Text('Continuar de onde parou'),
          subtitle: const Text('Reabre o vídeo no ponto em que você saiu'),
          value: s.resumePlayback,
          onChanged: (v) => _set(s.copyWith(resumePlayback: v)),
        ),
        if (Platform.isAndroid)
          SwitchListTile(
            secondary: const IconBadge(Icons.memory_rounded, Color(0xFF6D4C41), size: 36),
            title: const Text('Decodificação por hardware'),
            subtitle: const Text('Mais leve na bateria; desligue se o vídeo travar'),
            value: s.hwDecoder,
            onChanged: (v) => _set(s.copyWith(hwDecoder: v)),
          ),
        if (Platform.isAndroid)
          SwitchListTile(
            secondary: const IconBadge(Icons.headphones_rounded, Color(0xFF8E24AA), size: 36),
            title: const Text('Tocar em segundo plano'),
            subtitle: const Text('O áudio continua ao sair do app'),
            value: s.playInBackground,
            onChanged: (v) => _set(s.copyWith(playInBackground: v)),
          ),
        ListTile(
          leading: const IconBadge(Icons.subtitles_rounded, Color(0xFFF9A825), size: 36),
          title: const Text('Legendas'),
          subtitle: Text('Tamanho ${(s.subtitleScale * 100).round()}%${s.subtitleBox ? ', com fundo escuro' : ''}'),
          onTap: () => showSubtitleStyleSheet(context),
        ),
      ],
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
              const Expanded(child: Text('Formato padrão ao compactar')),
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
        ],
      ),
    ),
  );
}

const _trashDayOptions = [7, 15, 30, 60, 90];

/// "Limpar cache agora" e quanto tempo os itens ficam na lixeira.
class CleanupTiles extends StatelessWidget {
  const CleanupTiles(this.s, {super.key});
  final Settings s;

  Future<void> _clearNow(BuildContext context) async {
    showSnack(context, 'Limpando…');
    try {
      final freed = await clearCacheNow();
      if (context.mounted) showSnack(context, '${formatBytes(freed)} liberados');
    } on Object catch (e) {
      if (context.mounted) showSnack(context, 'Não foi possível limpar: $e');
    }
  }

  Future<void> _setTrashDays(BuildContext context, int days) async {
    _set(s.copyWith(trashDays: days));
    try {
      // A limpeza agendada recebe os dias na hora de agendar: reagenda com o valor novo.
      if (s.autoCleanDays > 0) await applyAutoClean(s.autoCleanDays);
    } on Object catch (e) {
      if (context.mounted) showSnack(context, 'Não foi possível reagendar: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        leading: IconBadge(Icons.cleaning_services_rounded, toolColor('clean'), size: 36),
        title: const Text('Limpar cache agora'),
        subtitle: const Text('Miniaturas e arquivos temporários'),
        onTap: () => _clearNow(context),
      ),
      ListTile(
        leading: IconBadge(Icons.auto_delete_rounded, toolColor('trash'), size: 36),
        title: const Text('Dias na lixeira'),
        subtitle: const Text('Depois disso, a limpeza automática apaga de vez'),
        trailing: DropdownButton<int>(
          value: _trashDayOptions.contains(s.trashDays) ? s.trashDays : null,
          hint: Text('${s.trashDays}'),
          underline: const SizedBox.shrink(),
          items: [for (final d in _trashDayOptions) DropdownMenuItem(value: d, child: Text('$d dias'))],
          onChanged: (d) => d == null ? null : _setTrashDays(context, d),
        ),
      ),
    ],
  );
}
