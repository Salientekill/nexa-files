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
        return Scaffold(
          appBar: AppBar(title: const Text('Configurações')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              const SectionHeader('Aparência'),
              ThemePicker(settings: s),
              const SectionHeader('Exibição'),
              DisplaySection(s),
              const SectionHeader('Pastas'),
              FoldersSection(s),
              const SectionHeader('Player de vídeo'),
              PlayerSection(s),
              const SectionHeader('Compactação'),
              ArchiveSection(s),
              const SectionHeader('Editor de texto'),
              EditorSection(s),
              const SectionHeader('Rede'),
              NetworkSection(s),
              if (Platform.isAndroid) ...[const SectionHeader('Apps'), AppsSection(s)],
              const SectionHeader('Segurança'),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: IconBadge(Icons.delete_outline_rounded, toolColor('trash'), size: 36),
                      title: const Text('Usar a lixeira'),
                      subtitle: const Text('Excluir move para a Lixeira do Nexa Files, de onde dá para restaurar'),
                      value: s.useTrash,
                      onChanged: (v) => app.updateSettings(s.copyWith(useTrash: v)),
                    ),
                    SwitchListTile(
                      secondary: IconBadge(Icons.fingerprint_rounded, toolColor('vault'), size: 36),
                      title: const Text('Bloquear o app'),
                      subtitle: const Text('Pede digital, rosto ou PIN do aparelho ao abrir o Nexa Files'),
                      value: s.appLock,
                      onChanged: (v) async {
                        // Liga só depois de confirmar que a pessoa consegue desbloquear.
                        if (v && !await authenticateDevice('Confirmar o bloqueio do Nexa Files')) {
                          if (context.mounted) showSnack(context, 'Configure uma digital ou PIN no aparelho antes.');
                          return;
                        }
                        app.updateSettings(app.settings.copyWith(appLock: v));
                      },
                    ),
                    SwitchListTile(
                      secondary: IconBadge(Icons.lock_person_rounded, toolColor('cloud'), size: 36),
                      title: const Text('Pedir desbloqueio para abrir servidores'),
                      subtitle: const Text('Digital, rosto ou PIN antes de conectar a um servidor salvo'),
                      value: s.lockServers,
                      onChanged: (v) => app.updateSettings(s.copyWith(lockServers: v)),
                    ),
                  ],
                ),
              ),
              const SectionHeader('Limpeza'),
              Card(
                child: Column(
                  children: [
                    _AutoCleanTile(days: s.autoCleanDays, trashDays: s.trashDays),
                    CleanupTiles(s),
                  ],
                ),
              ),
              const SectionHeader('Backup das configurações'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: IconBadge(Icons.save_alt_rounded, toolColor('backup'), size: 36),
                      title: const Text('Salvar configurações'),
                      subtitle: const Text('Favoritos, servidores e preferências (senhas não vão junto)'),
                      onTap: () => _exportSettings(context),
                    ),
                    ListTile(
                      leading: const IconBadge(Icons.settings_backup_restore_rounded, Color(0xFF0277BD), size: 36),
                      title: const Text('Restaurar configurações'),
                      onTap: () => _importSettings(context),
                    ),
                    ListTile(
                      leading: const IconBadge(Icons.restart_alt_rounded, Color(0xFF757575), size: 36),
                      title: const Text('Restaurar configurações padrão'),
                      subtitle: const Text('Mantém favoritos, servidores, senhas e o bloqueio do app'),
                      onTap: () => restoreDefaultSettings(context),
                    ),
                  ],
                ),
              ),
              const SectionHeader('Sobre'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: Image.asset('assets/icon/icon.png', width: 36, height: 36),
                      ),
                      title: FutureBuilder<PackageInfo>(
                        future: PackageInfo.fromPlatform(),
                        builder: (_, snap) => Text('Nexa Files ${snap.data?.version ?? ''}'),
                      ),
                      subtitle: const Text(
                        '© 2026 Salientekill. Sem anúncios nem rastreamento; uso comercial proibido. '
                        'Nada sai do aparelho sem você pedir.',
                      ),
                    ),
                    SwitchListTile(
                      secondary: const IconBadge(Icons.system_update_rounded, Color(0xFF3D8BFD), size: 36),
                      title: const Text('Verificar atualizações ao abrir'),
                      subtitle: const Text('Consulta o GitHub do Nexa no máximo a cada 12 horas'),
                      value: s.checkUpdates,
                      onChanged: (v) => app.updateSettings(app.settings.copyWith(checkUpdates: v)),
                    ),
                    ListTile(
                      leading: const IconBadge(Icons.refresh_rounded, Color(0xFF0277BD), size: 36),
                      title: const Text('Procurar atualização agora'),
                      onTap: () => checkForUpdates(context, manual: true),
                    ),
                    ListTile(
                      leading: const IconBadge(Icons.bug_report_rounded, Color(0xFF6D4C41), size: 36),
                      title: const Text('Exportar diagnóstico'),
                      subtitle: const Text(
                        'Registros de lentidão e travamentos para Download (sem conteúdo de arquivos)',
                      ),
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
    if (dest == null) throw const FileSystemException('pasta Download não encontrada');
    final path = await PerfLog.instance.export(
      dest,
      header:
          'Versão ${info.version}+${info.buildNumber} • ${Platform.operatingSystem} ${Platform.operatingSystemVersion} • '
          '${Platform.numberOfProcessors} núcleos',
    );
    if (context.mounted) showSnack(context, 'Diagnóstico salvo em ${AppState.instance.friendlyPath(path)}');
  } on Exception catch (e) {
    if (context.mounted) showSnack(context, 'Não foi possível exportar o diagnóstico: $e');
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
      if (mounted) showSnack(context, 'Não foi possível agendar: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _last;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Apaga sozinho miniaturas em cache, arquivos temporários e o que está há mais de '
            '${widget.trashDays} dias na lixeira.',
          ),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Desligada')),
              ButtonSegment(value: 1, label: Text('Diária')),
              ButtonSegment(value: 7, label: Text('Semanal')),
              ButtonSegment(value: 30, label: Text('Mensal')),
            ],
            selected: {widget.days},
            showSelectedIcon: false,
            onSelectionChanged: (v) => _set(v.first),
          ),
          if (last != null) ...[
            const SizedBox(height: 8),
            Text(
              'Última: ${formatDate(last.at)} • ${formatBytes(last.freed)} liberados (${last.files} itens)',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (!Platform.isAndroid && widget.days > 0) ...[
            const SizedBox(height: 4),
            Text('No Windows, roda ao abrir o app.', style: Theme.of(context).textTheme.bodySmall),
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
    if (context.mounted) showSnack(context, 'Salvo em ${app.friendlyPath(path)}');
  } on FileSystemException catch (e) {
    if (context.mounted) showSnack(context, 'Não foi possível salvar: ${e.message}');
  }
}

Future<void> _importSettings(BuildContext context) async {
  final picked = await pickFiles(context, FileKind.code, exts: const {'json'}, title: 'Escolha o backup (.json)');
  if (picked == null || picked.isEmpty || !context.mounted) return;
  try {
    AppState.instance.importJson(await File(picked.first).readAsString());
    if (context.mounted) showSnack(context, 'Configurações restauradas');
  } on Object catch (e) {
    if (context.mounted) showSnack(context, e is FormatException ? e.message : 'Arquivo inválido');
  }
}
