import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import 'analysis/analysis_page.dart';
import 'browser/browser_controller.dart';
import 'browser/browser_page.dart';
import 'home/home_drawer.dart';
import 'home/home_page.dart';
import 'network/network_page.dart';
import 'tab_strip.dart';
import 'tasks_panel.dart';
import 'volume_watcher.dart';
import 'widgets/swipe_switcher.dart';

/// Aba atual do app. Outras telas usam [openFolder] para pular para o navegador.
class Nav extends ValueNotifier<int> {
  Nav._() : super(0);
  static final instance = Nav._();

  static const home = 0, files = 1, analysis = 2, network = 3;

  @override
  set value(int v) {
    if (v == files) BrowserController.instance.ensureTab();
    super.value = v;
  }

  /// Mostra uma pasta vinda de outra tela (resultado de busca, favorito, download).
  void openFolder(String path) {
    BrowserController.instance.reveal(path);
    value = files;
  }

  /// Abre um local (armazenamento, pasta do menu) em uma janela.
  void openPlace(String path) {
    BrowserController.instance.openPlace(path);
    value = files;
  }

  /// Arrastar passa entre as abas da faixa: Início e cada janela aberta. Devolve como voltar; null = não há vizinha
  /// desse lado (Análise e Rede ficam só na barra de baixo).
  VoidCallback? step(int direction) {
    final browser = BrowserController.instance;
    final from = value, fromTab = browser.index;
    if (from != home && from != files) return null;
    browser.tab; // reabre as abas da última vez, se ainda não abriu
    final next = (from == home ? -1 : fromTab) + direction;
    if (next < -1 || next >= browser.tabs.length) return null;
    if (next >= 0) browser.switchTab(next);
    value = next < 0 ? home : files;
    return () {
      if (fromTab < browser.tabs.length) browser.switchTab(fromTab);
      value = from;
    };
  }
}

class Shell extends StatelessWidget {
  const Shell({super.key});

  static final scaffoldKey = GlobalKey<ScaffoldState>();
  static const _pagesKey = ValueKey('pages');

  static List<(IconData, IconData, String)> _destinations(AppLocalizations l) => [
    (Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, l.uiTabHome),
    (Icons.folder_outlined, Icons.folder_rounded, l.uiTabFiles),
    (Icons.pie_chart_outline_rounded, Icons.pie_chart_rounded, l.uiTabAnalysis),
    (Icons.wifi_tethering_rounded, Icons.wifi_tethering_rounded, l.uiTabNetwork),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return ValueListenableBuilder<int>(
      valueListenable: Nav.instance,
      builder: (context, index, _) {
        final pages = _FadeThroughStack(
          index: index,
          children: const [HomePage(), BrowserPage(), AnalysisPage(), NetworkPage()],
        );
        final tabbed = index == Nav.home || index == Nav.files;
        final body = Stack(
          children: [
            Column(
              children: [
                if (tabbed) const SafeArea(bottom: false, child: TabStrip()),
                Expanded(
                  // A faixa já desviou da barra de status. A chave guarda o estado das telas quando ela some.
                  key: _pagesKey,
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: tabbed,
                    child: SwipeSwitcher(onSwipe: Nav.instance.step, child: pages),
                  ),
                ),
              ],
            ),
            const Positioned(left: 0, right: 0, bottom: 0, child: TasksPanel()),
            const VolumeWatcher(),
          ],
        );
        void go(int i) => Nav.instance.value = i;
        if (wide) {
          return Scaffold(
            key: scaffoldKey,
            drawer: const HomeDrawer(),
            drawerEnableOpenDragGesture: index == Nav.home,
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: index,
                  onDestinationSelected: go,
                  labelType: NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset('assets/icon/logo.png', width: 40, height: 40),
                    ),
                  ),
                  destinations: [
                    for (final (icon, sel, label) in _destinations(context.l10n))
                      NavigationRailDestination(icon: Icon(icon), selectedIcon: Icon(sel), label: Text(label)),
                  ],
                ),
                Expanded(child: body),
              ],
            ),
          );
        }
        return Scaffold(
          key: scaffoldKey,
          drawer: const HomeDrawer(),
          drawerEnableOpenDragGesture: index == Nav.home,
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: go,
            destinations: [
              for (final (icon, sel, label) in _destinations(context.l10n))
                NavigationDestination(icon: Icon(icon), selectedIcon: Icon(sel), label: label),
            ],
          ),
        );
      },
    );
  }
}

/// Como um IndexedStack (cada aba guarda seu estado), mas a troca de aba é um "fade through" do
/// Material: a aba nova surge com leve zoom enquanto a antiga some. Abas fora de vista não animam.
class _FadeThroughStack extends StatelessWidget {
  const _FadeThroughStack({required this.index, required this.children});
  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final (i, child) in children.indexed)
          _Fading(key: ValueKey(i), visible: i == index, instant: reduce, child: child),
      ],
    );
  }
}

class _Fading extends StatelessWidget {
  const _Fading({super.key, required this.visible, required this.instant, required this.child});
  final bool visible;
  final bool instant;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !visible,
    child: ExcludeFocus(
      excluding: !visible,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: visible ? 1 : 0),
        duration: instant ? Duration.zero : Duration(milliseconds: visible ? 260 : 120),
        curve: visible ? Curves.easeOutCubic : Curves.easeIn,
        // Mesma árvore em todos os quadros: trocar a estrutura recriaria a aba e perderia o estado.
        builder: (context, t, child) => Offstage(
          offstage: t == 0,
          child: Opacity(
            opacity: t,
            child: Transform.scale(scale: .97 + .03 * t, child: child),
          ),
        ),
        // Só a aba escondida para de animar; o esmaecimento acima continua rodando.
        child: TickerMode(enabled: visible, child: child),
      ),
    ),
  );
}
