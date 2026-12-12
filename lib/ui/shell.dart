import 'package:material_ui/material_ui.dart';

import 'analysis/analysis_page.dart';
import 'browser/browser_controller.dart';
import 'browser/browser_page.dart';
import 'home/home_page.dart';
import 'network/network_page.dart';
import 'tasks_panel.dart';
import 'volume_watcher.dart';

/// Aba atual do app. Outras telas usam [openFolder] para pular para o navegador.
class Nav extends ValueNotifier<int> {
  Nav._() : super(0);
  static final instance = Nav._();

  static const home = 0, files = 1, analysis = 2, network = 3;

  void openFolder(String path, {bool newTab = false}) {
    BrowserController.instance.open(path, newTab: newTab);
    value = files;
  }
}

class Shell extends StatelessWidget {
  const Shell({super.key});

  static const _destinations = [
    (Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Início'),
    (Icons.folder_outlined, Icons.folder_rounded, 'Arquivos'),
    (Icons.pie_chart_outline_rounded, Icons.pie_chart_rounded, 'Análise'),
    (Icons.wifi_tethering_rounded, Icons.wifi_tethering_rounded, 'Rede'),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return ValueListenableBuilder<int>(
      valueListenable: Nav.instance,
      builder: (context, index, _) {
        final pages = IndexedStack(
          index: index,
          children: const [HomePage(), BrowserPage(), AnalysisPage(), NetworkPage()],
        );
        final body = Stack(
          children: [
            pages,
            const Positioned(left: 0, right: 0, bottom: 0, child: TasksPanel()),
            const VolumeWatcher(),
          ],
        );
        void go(int i) => Nav.instance.value = i;
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: index,
                  onDestinationSelected: go,
                  labelType: NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Icon(Icons.folder_special_rounded, size: 32, color: Theme.of(context).colorScheme.primary),
                  ),
                  destinations: [
                    for (final (icon, sel, label) in _destinations)
                      NavigationRailDestination(icon: Icon(icon), selectedIcon: Icon(sel), label: Text(label)),
                  ],
                ),
                Expanded(child: body),
              ],
            ),
          );
        }
        return Scaffold(
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: go,
            destinations: [
              for (final (icon, sel, label) in _destinations)
                NavigationDestination(icon: Icon(icon), selectedIcon: Icon(sel), label: label),
            ],
          ),
        );
      },
    );
  }
}
