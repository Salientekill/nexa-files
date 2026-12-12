import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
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
                child: SwitchListTile(
                  secondary: const Icon(Icons.delete_outline_rounded),
                  title: const Text('Usar a lixeira'),
                  subtitle: const Text('Excluir move para a Lixeira do Nexa Files, de onde dá para restaurar'),
                  value: s.useTrash,
                  onChanged: (v) => app.updateSettings(s.copyWith(useTrash: v)),
                ),
              ),
              const SectionHeader('Sobre'),
              const Card(
                child: ListTile(
                  leading: Icon(Icons.folder_special_rounded),
                  title: Text('Nexa Files 1.0.0'),
                  subtitle: Text(
                    'Gerenciador de arquivos de código aberto. Funciona 100% offline; '
                    'nada é enviado para a internet.',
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
