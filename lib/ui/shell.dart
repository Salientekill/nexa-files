import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../l10n/l10n.dart';
import 'analysis/analysis_page.dart';
import 'browser/browser_controller.dart';
import 'browser/browser_page.dart';
import 'floating_nav_bar.dart';
import 'home/home_drawer.dart';
import 'home/home_page.dart';
import 'home/simple_home.dart';
import 'network/network_page.dart';
import 'tab_strip.dart';
import 'tasks_panel.dart';
import 'volume_watcher.dart';
import 'widgets/line_icon.dart';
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

  /// Menu lateral aberto. O Android precisa saber antes do gesto de voltar, senão fecha o app em vez do menu.
  static final drawerOpen = ValueNotifier(false);
  static const _pagesKey = ValueKey('pages');

  static List<(IconData, String)> _destinations(AppLocalizations l) => [
    (Icons.home_rounded, l.uiTabHome),
    (Icons.folder_rounded, l.uiTabFiles),
    (Icons.pie_chart_rounded, l.uiTabAnalysis),
    (Icons.wifi_tethering_rounded, l.uiTabNetwork),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return _SimpleSwitch(
      builder: (context, simple) => ValueListenableBuilder<int>(
        valueListenable: Nav.instance,
        builder: (context, index, _) {
          // Só o Início muda: o que se abre dele é igual, e a faixa de abas traz de volta.
          if (simple && index == Nav.home) {
            return const Scaffold(
              body: Stack(
                children: [
                  SimpleHome(),
                  Positioned(left: 0, right: 0, bottom: 0, child: TasksPanel()),
                  VolumeWatcher(),
                ],
              ),
            );
          }
          final pages = _FadeThroughStack(
            index: index,
            children: const [HomePage(), BrowserPage(), AnalysisPage(), NetworkPage()],
          );
          // O contexto é o de dentro do Scaffold: só ali o MediaQuery já conta a barra flutuante.
          Widget body(BuildContext context) => Stack(
            children: [
              Column(
                children: [
                  const SafeArea(bottom: false, child: TabStrip()),
                  Expanded(
                    // A faixa já desviou da barra de status. A chave guarda o estado das telas quando ela some.
                    key: _pagesKey,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: SwipeSwitcher(onSwipe: Nav.instance.step, child: pages),
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                // Com arquivos marcados sobe para cima da barra de ações: é por ela que se põe outra cópia na fila.
                child: ListenableBuilder(
                  listenable: BrowserController.instance,
                  builder: (context, panel) => Padding(
                    padding: EdgeInsets.only(
                      bottom: index == Nav.files && BrowserController.instance.tab.selected.isNotEmpty
                          ? FloatingBar.extentOf(context)
                          : 0,
                    ),
                    child: panel,
                  ),
                  child: const TasksPanel(),
                ),
              ),
              const VolumeWatcher(),
            ],
          );
          void go(int i) => Nav.instance.value = i;
          if (wide) {
            return Scaffold(
              key: scaffoldKey,
              drawer: const HomeDrawer(),
              onDrawerChanged: (open) => drawerOpen.value = open,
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
                      for (final (icon, label) in _destinations(context.l10n))
                        NavigationRailDestination(icon: LineIcon(icon), label: Text(label)),
                    ],
                  ),
                  Expanded(child: Builder(builder: body)),
                ],
              ),
            );
          }
          final browser = BrowserController.instance;
          return Scaffold(
            key: scaffoldKey,
            drawer: const HomeDrawer(),
            onDrawerChanged: (open) => drawerOpen.value = open,
            drawerEnableOpenDragGesture: index == Nav.home,
            // As telas passam por baixo da barra flutuante; o Scaffold avisa a altura dela em MediaQuery.padding.
            extendBody: true,
            body: Builder(
              builder: (context) {
                final media = MediaQuery.of(context);
                // O botão "+" de uma tela interna olha o viewPadding.
                return MediaQuery(
                  data: media.copyWith(viewPadding: media.viewPadding.copyWith(bottom: media.padding.bottom)),
                  child: Builder(builder: body),
                );
              },
            ),
            // Com arquivos marcados, a barra de ações fica no lugar dela.
            bottomNavigationBar: ListenableBuilder(
              listenable: browser,
              builder: (context, _) => index == Nav.files && browser.tab.selected.isNotEmpty
                  ? SizedBox(height: MediaQuery.paddingOf(context).bottom)
                  : FloatingNavBar(index: index, items: _destinations(context.l10n), onTap: go),
            ),
          );
        },
      ),
    );
  }
}

/// Avisa só quando o modo simples liga ou desliga: o resto das mudanças do app não redesenha a tela inteira.
class _SimpleSwitch extends StatefulWidget {
  const _SimpleSwitch({required this.builder});
  final Widget Function(BuildContext context, bool simple) builder;

  @override
  State<_SimpleSwitch> createState() => _SimpleSwitchState();
}

class _SimpleSwitchState extends State<_SimpleSwitch> {
  bool _simple = AppState.instance.settings.simple;

  @override
  void initState() {
    super.initState();
    AppState.instance.addListener(_changed);
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final now = AppState.instance.settings.simple;
    if (now != _simple) setState(() => _simple = now);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _simple);
}

/// Como um IndexedStack (cada aba guarda seu estado), mas a aba nova surge esmaecendo. A antiga some na hora: animar
/// as duas, e com zoom, travava a troca. Abas fora de vista não animam.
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
        duration: instant ? Duration.zero : Duration(milliseconds: visible ? 160 : 0),
        curve: Curves.easeOutCubic,
        // Mesma árvore em todos os quadros: trocar a estrutura recriaria a aba e perderia o estado.
        builder: (context, t, child) => Offstage(
          offstage: t == 0,
          child: Opacity(opacity: t, child: child),
        ),
        // Só a aba escondida para de animar; o esmaecimento acima continua rodando.
        child: TickerMode(enabled: visible, child: child),
      ),
    ),
  );
}
