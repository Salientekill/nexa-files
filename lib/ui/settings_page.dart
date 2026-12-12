import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/auto_clean.dart';
import '../core/auto_clean_scheduler.dart';
import '../core/format.dart';
import '../core/fs.dart';
import '../core/file_kinds.dart';
import 'app_lock.dart';
import 'widgets/file_picker_page.dart';
import 'widgets/common.dart';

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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Tema', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text('Sistema'),
                              icon: Icon(Icons.brightness_auto_rounded),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text('Claro'),
                              icon: Icon(Icons.light_mode_rounded),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text('Escuro'),
                              icon: Icon(Icons.dark_mode_rounded),
                            ),
                          ],
                          selected: {s.themeMode},
                          onSelectionChanged: (v) => app.updateSettings(s.copyWith(themeMode: v.first)),
                        ),
                      ),
                      if (s.themeMode != ThemeMode.light)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(Icons.contrast_rounded),
                          title: const Text('Preto puro (OLED)'),
                          subtitle: const Text('Fundo totalmente preto no tema escuro: economiza bateria'),
                          value: s.oled,
                          onChanged: (v) => app.updateSettings(s.copyWith(oled: v)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    if (Platform.isAndroid)
                      SwitchListTile(
                        secondary: const Icon(Icons.palette_rounded),
                        title: const Text('Cores do papel de parede'),
                        subtitle: const Text('Material You (Android 12+)'),
                        value: s.dynamicColor,
                        onChanged: (v) => app.updateSettings(s.copyWith(dynamicColor: v)),
                      ),
                    SwitchListTile(
                      secondary: const Icon(Icons.visibility_rounded),
                      title: const Text('Mostrar arquivos ocultos'),
                      subtitle: const Text('Itens que começam com "."'),
                      value: s.showHidden,
                      onChanged: (v) => app.updateSettings(s.copyWith(showHidden: v)),
                    ),
                  ],
                ),
              ),
              const SectionHeader('Segurança'),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.delete_outline_rounded),
                      title: const Text('Usar a lixeira'),
                      subtitle: const Text('Excluir move para a Lixeira do Nexa Files, de onde dá para restaurar'),
                      value: s.useTrash,
                      onChanged: (v) => app.updateSettings(s.copyWith(useTrash: v)),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.fingerprint_rounded),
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
                  ],
                ),
              ),
              const SectionHeader('Backup das configurações'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.save_alt_rounded),
                      title: const Text('Salvar configurações'),
                      subtitle: const Text('Favoritos, servidores e preferências (senhas não vão junto)'),
                      onTap: () => _exportSettings(context),
                    ),
                    ListTile(
                      leading: const Icon(Icons.settings_backup_restore_rounded),
                      title: const Text('Restaurar configurações'),
                      onTap: () => _importSettings(context),
                    ),
                  ],
                ),
              ),
              const SectionHeader('Limpeza automática'),
              Card(child: _AutoCleanTile(days: s.autoCleanDays)),
              const SectionHeader('Sobre'),
              const Card(
                child: ListTile(
                  leading: Icon(Icons.folder_special_rounded),
                  title: Text('Nexa Files 1.6.0'),
                  subtitle: Text(
                    'Gerenciador de arquivos de código aberto, sem anúncios nem rastreamento. '
                    'Nada sai do aparelho sem você pedir.',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Limpa miniaturas, cache e itens com mais de 30 dias na lixeira, sozinha, de tempos em tempos.
class _AutoCleanTile extends StatefulWidget {
  const _AutoCleanTile({required this.days});
  final int days;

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
          const Text(
            'Apaga sozinho miniaturas em cache, arquivos temporários e o que está há mais de 30 dias na lixeira.',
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
