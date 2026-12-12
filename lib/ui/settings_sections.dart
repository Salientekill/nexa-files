import 'dart:io';

import 'package:material_ui/material_ui.dart';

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
import 'viewers/player_menu.dart';
import 'viewers/video_controls.dart' show playbackSpeeds;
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
        ListTile(
          leading: const IconBadge(Icons.visibility_off_rounded, Color(0xFF546E7A), size: 36),
          title: const Text('Itens ocultos'),
          subtitle: Text(
            _app.hiddenPaths.isEmpty
                ? 'Escondidos com "Ocultar da lista"'
                : '${plural(_app.hiddenPaths.length, 'item', 'itens')} fora da lista do navegador',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            final nav = Navigator.of(context);
            // Com o bloqueio do app ligado, a lista do que foi escondido também pede a digital/PIN.
            if (_app.settings.appLock && !await authenticateDevice('Abrir os itens ocultos')) return;
            nav.push(MaterialPageRoute<void>(builder: (_) => const HiddenItemsPage()));
          },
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
        SwitchListTile(
          secondary: const IconBadge(Icons.hide_image_rounded, Color(0xFF546E7A), size: 36),
          title: const Text('Respeitar .nomedia'),
          subtitle: const Text('Imagens, Vídeos e Áudio ignoram pastas marcadas, como nas galerias'),
          value: s.respectNomedia,
          onChanged: (v) => _set(s.copyWith(respectNomedia: v)),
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
        ListTile(
          leading: const IconBadge(Icons.speed_rounded, Color(0xFF00897B), size: 36),
          title: const Text('Velocidade padrão'),
          subtitle: const Text('No player, o menu de velocidade muda só o vídeo aberto'),
          trailing: _Choice<double>(
            value: s.defaultSpeed,
            options: playbackSpeeds,
            label: (v) => '${v}x',
            onChanged: (v) => _set(s.copyWith(defaultSpeed: v)),
          ),
        ),
        ListTile(
          leading: const IconBadge(Icons.fast_forward_rounded, Color(0xFF3949AB), size: 36),
          title: const Text('Avanço do toque duplo'),
          subtitle: const Text('Toque duas vezes nas laterais do vídeo'),
          trailing: _Choice<int>(
            value: s.doubleTapSeek,
            options: const [5, 10, 15, 30],
            label: (v) => '$v s',
            onChanged: (v) => _set(s.copyWith(doubleTapSeek: v)),
          ),
        ),
        ListTile(
          leading: const IconBadge(Icons.playlist_play_rounded, Color(0xFFE53935), size: 36),
          title: const Text('Ao terminar o vídeo'),
          trailing: _Choice<VideoEndAction>(
            value: s.videoEnd,
            options: VideoEndAction.values,
            label: (v) => v.label,
            onChanged: (v) => _set(s.copyWith(videoEnd: v)),
          ),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.swipe_vertical_rounded, Color(0xFFFB8C00), size: 36),
          title: const Text('Gestos de brilho e volume'),
          subtitle: const Text('Arrastar na vertical: esquerda brilho, direita volume'),
          value: s.playerGestures,
          onChanged: (v) => _set(s.copyWith(playerGestures: v)),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.screen_rotation_rounded, Color(0xFF5E35B1), size: 36),
          title: const Text('Abrir na horizontal'),
          subtitle: const Text('Gira a tela conforme o vídeo; desligado, abre em pé'),
          value: s.openLandscape,
          onChanged: (v) => _set(s.copyWith(openLandscape: v)),
        ),
        if (Platform.isAndroid)
          SwitchListTile(
            secondary: const IconBadge(Icons.headset_off_rounded, Color(0xFF6D4C41), size: 36),
            title: const Text('Pausar ao desconectar o fone'),
            subtitle: const Text('Vale para fone com fio e Bluetooth'),
            value: s.pauseOnNoisy,
            onChanged: (v) => _set(s.copyWith(pauseOnNoisy: v)),
          ),
      ],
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
  Widget build(BuildContext context) => DropdownButton<T>(
    value: options.contains(value) ? value : null,
    hint: Text(label(value)),
    underline: const SizedBox.shrink(),
    items: [for (final o in options) DropdownMenuItem(value: o, child: Text(label(o)))],
    onChanged: (v) => v == null ? null : onChanged(v),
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
          const SizedBox(height: 16),
          const Text('Compressão padrão do ZIP'),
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
          title: const Text('Copiar o APK antes de desinstalar'),
          subtitle: const Text('Dá para reinstalar depois, mesmo sem a loja'),
          value: s.backupBeforeUninstall,
          onChanged: (v) => _set(s.copyWith(backupBeforeUninstall: v)),
        ),
        _FolderTile(
          icon: Icons.inventory_2_rounded,
          color: toolColor('apps'),
          title: 'Pasta de backup de apps',
          value: s.appBackupDir,
          effective: appBackupPath(),
          apply: (p) => s.copyWith(appBackupDir: p),
        ),
        SwitchListTile(
          secondary: IconBadge(Icons.cleaning_services_rounded, toolColor('clean'), size: 36),
          title: const Text('Oferecer limpar as pastas do app ao desinstalar'),
          subtitle: const Text('Android/data, media e obb que o app deixou para trás'),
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
          title: const Text('Tamanho da fonte do editor'),
          trailing: _Choice<int>(
            value: s.editorFontSize,
            options: const [12, 14, 16, 18, 20],
            label: (v) => '$v',
            onChanged: (v) => _set(s.copyWith(editorFontSize: v)),
          ),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.wrap_text_rounded, Color(0xFF00897B), size: 36),
          title: const Text('Quebrar linhas'),
          subtitle: const Text('Linhas longas continuam embaixo, sem rolar para o lado'),
          value: s.editorWrap,
          onChanged: (v) => _set(s.copyWith(editorWrap: v)),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.format_list_numbered_rounded, Color(0xFF5E35B1), size: 36),
          title: const Text('Números de linha'),
          value: s.editorLineNumbers,
          onChanged: (v) => _set(s.copyWith(editorLineNumbers: v)),
        ),
        SwitchListTile(
          secondary: const IconBadge(Icons.save_as_rounded, Color(0xFF3D8BFD), size: 36),
          title: const Text('Salvar automaticamente'),
          subtitle: const Text('Grava o arquivo alguns segundos depois de cada mudança'),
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
      'Porta do servidor FTP',
      initial: s.ftpPort == 0 ? '' : '${s.ftpPort}',
      label: 'Porta (vazio = automática)',
      validate: (t) {
        final v = t.trim();
        if (v.isEmpty) return null;
        final n = int.tryParse(v);
        return n == null || n != clampFtpPort(n) ? 'Use um número de 1025 a 65534' : null;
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
          title: const Text('Porta do servidor FTP'),
          subtitle: Text(s.ftpPort == 0 ? 'Automática (2121 ou outra livre)' : '${s.ftpPort}'),
          trailing: s.ftpPort == 0
              ? null
              : IconButton(
                  tooltip: 'Voltar à automática',
                  icon: const Icon(Icons.restart_alt_rounded),
                  onPressed: () => _set(s.copyWith(ftpPort: 0)),
                ),
          onTap: () => _pickPort(context),
        ),
        const _FtpPasswordTile(),
        SwitchListTile(
          secondary: IconBadge(Icons.cloud_sync_rounded, toolColor('cloud'), size: 36),
          title: const Text('Enviar de volta arquivos editados'),
          subtitle: const Text('Ao voltar de outro app, oferece enviar ao servidor o arquivo remoto alterado'),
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
      showSnack(context, password.isEmpty ? 'Senha aleatória a cada início' : 'Senha fixa salva');
    } on Object catch (e) {
      if (mounted) showSnack(context, 'Não foi possível salvar a senha: $e');
    }
  }

  Future<void> _edit() async {
    final p = await promptText(
      context,
      'Senha fixa do FTP',
      label: 'Senha (vazio = aleatória)',
      obscure: true,
      ok: 'Salvar',
      validate: (t) => t.trim().isNotEmpty && t.trim().length < 4 ? 'Use pelo menos 4 caracteres' : null,
    );
    if (p != null) await _save(p);
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: IconBadge(Icons.password_rounded, toolColor('vault'), size: 36),
    title: const Text('Senha fixa do FTP'),
    subtitle: Text(switch (_fixed) {
      null => '…',
      true => 'Definida (o usuário continua "nexa")',
      false => 'Nenhuma: muda a cada início',
    }),
    trailing: _fixed == true
        ? IconButton(
            tooltip: 'Voltar à senha aleatória',
            icon: const Icon(Icons.restart_alt_rounded),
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
      ListTile(
        leading: IconBadge(Icons.history_toggle_off_rounded, toolColor('cast'), size: 36),
        title: const Text('Limpar histórico de reprodução'),
        subtitle: const Text('Esquece onde você parou em cada vídeo'),
        onTap: () => _clearHistory(context),
      ),
    ],
  );

  Future<void> _clearHistory(BuildContext context) async {
    try {
      final n = await ResumeStore.clear();
      if (!context.mounted) return;
      showSnack(context, n == 0 ? 'O histórico já estava vazio' : 'Histórico limpo: ${plural(n, 'vídeo', 'vídeos')}');
    } on Object catch (e) {
      if (context.mounted) showSnack(context, 'Não foi possível limpar: $e');
    }
  }
}

/// Volta as preferências ao padrão. O bloqueio do app fica como está (desligá-lo exige a digital);
/// favoritos, servidores e senhas não são tocados.
Future<void> restoreDefaultSettings(BuildContext context) async {
  final ok = await confirm(
    context,
    'Restaurar configurações padrão?',
    'Tema, exibição, player e limpeza voltam ao original. Favoritos, servidores, senhas e o bloqueio do app '
        'continuam como estão.',
    ok: 'Restaurar',
  );
  if (!ok || !context.mounted) return;
  final before = _app.settings;
  _set(const Settings().copyWith(appLock: before.appLock));
  try {
    // A limpeza automática agendada volta a "Desligada" junto com a opção.
    if (before.autoCleanDays > 0) await applyAutoClean(0);
  } on Object catch (e) {
    if (context.mounted) showSnack(context, 'Não foi possível desagendar a limpeza: $e');
    return;
  }
  if (context.mounted) showSnack(context, 'Configurações restauradas ao padrão');
}
