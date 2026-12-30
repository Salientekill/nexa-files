import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../l10n/l10n.dart';
import 'media/media_parts.dart' show MediaButton;
import 'widgets/line_icon.dart';

/// As três telas de quem acabou de instalar, antes de o app pedir a permissão. Quem só atualizou não vê.
class IntroGate extends StatelessWidget {
  const IntroGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: AppState.instance.firstRun,
    builder: (_, first, _) => first ? IntroPage(onDone: AppState.instance.introDone) : child,
  );
}

class IntroPage extends StatefulWidget {
  const IntroPage({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<IntroPage> createState() => _IntroPageState();
}

class _IntroPageState extends State<IntroPage> {
  final _pages = PageController();
  int _at = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next(int count) {
    if (_at == count - 1) return widget.onDone();
    final still = MediaQuery.disableAnimationsOf(context);
    still
        ? _pages.jumpToPage(_at + 1)
        : _pages.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    final slides = [
      (Icons.folder_rounded, l.introFilesTitle, l.introFilesText),
      if (Platform.isAndroid)
        (Icons.perm_phone_msg_rounded, l.introStatusTitle, l.introStatusText)
      else
        (Icons.send_rounded, l.introSendTitle, l.introSendText),
      (Icons.cleaning_services_rounded, l.introCleanTitle, l.introCleanText),
    ];
    return PopScope(
      canPop: _at == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _pages.jumpToPage(_at - 1);
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: TextButton(onPressed: widget.onDone, child: Text(l.introSkip)),
                    ),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _pages,
                      onPageChanged: (i) => setState(() => _at = i),
                      children: [
                        for (final (icon, title, text) in slides)
                          Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(horizontal: 32),
                              child: Column(
                                children: [
                                  Container(
                                    width: 200,
                                    height: 200,
                                    decoration: BoxDecoration(
                                      color: scheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(56),
                                    ),
                                    alignment: Alignment.center,
                                    child: LineIcon(icon, size: 96, color: scheme.primary),
                                  ),
                                  const SizedBox(height: 40),
                                  Text(
                                    title,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.25),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    text,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 15, height: 1.5, color: scheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  ExcludeSemantics(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 8,
                      children: [
                        for (var i = 0; i < slides.length; i++)
                          Container(
                            width: i == _at ? 26 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _at ? scheme.primary : scheme.outlineVariant,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  MediaButton(
                    icon: Icons.chevron_right_rounded,
                    label: _at == slides.length - 1 ? l.introStart : l.introNext,
                    onTap: () => _next(slides.length),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum Tip { tools, select, photos, dates }

/// Uma dica curta no lugar em que ela serve. Cada uma aparece uma vez, e só uma por vez que o app é aberto.
class TipCard extends StatefulWidget {
  const TipCard(this.tip, {super.key, this.margin = const EdgeInsets.fromLTRB(12, 4, 12, 8)});
  final Tip tip;
  final EdgeInsets margin;

  static Tip? _today; // a desta abertura do app

  @visibleForTesting
  static void reset() => _today = null;

  @override
  State<TipCard> createState() => _TipCardState();
}

class _TipCardState extends State<TipCard> {
  @override
  Widget build(BuildContext context) {
    final app = AppState.instance, tip = widget.tip;
    // Numa aba escondida ela gastaria a vez sem ninguém ver.
    if (!TickerMode.valuesOf(context).enabled || !app.wantsTip(tip.name)) return const SizedBox.shrink();
    if ((TipCard._today ??= tip) != tip) return const SizedBox.shrink();
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    return Container(
      margin: widget.margin,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 0),
      decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          LineIcon(Icons.lightbulb_outline_rounded, size: 22, color: scheme.primary),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(switch (tip) {
                  Tip.tools => l.tipTools,
                  Tip.select => l.tipSelect,
                  Tip.photos => l.tipPhotos,
                  Tip.dates => l.tipDates,
                }, style: TextStyle(color: scheme.onSurface, height: 1.35)),
                Wrap(
                  spacing: 16,
                  children: [
                    for (final (label, all) in [(l.vaultTriesOk, false), (l.tipNoMore, true)])
                      TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 44)),
                        onPressed: () => setState(() => app.tipSeen(tip.name, noMore: all)),
                        child: Text(label),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
