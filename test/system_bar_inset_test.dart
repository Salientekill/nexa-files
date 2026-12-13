import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/ui/widgets/system_bar_inset.dart';

void main() {
  /// Área que sobra para o app, e o teclado que ele enxerga, numa tela de 400x800.
  Future<(Rect, MediaQueryData)> layout(
    WidgetTester tester,
    EdgeInsets bars, {
    EdgeInsets keyboard = EdgeInsets.zero,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late MediaQueryData seen;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: const Size(400, 800), padding: bars, viewPadding: bars, viewInsets: keyboard),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SystemBarInset(
            child: Builder(
              builder: (c) {
                seen = MediaQuery.of(c);
                return const SizedBox.expand(key: Key('app'));
              },
            ),
          ),
        ),
      ),
    );
    return (tester.getRect(find.byKey(const Key('app'))), seen);
  }

  testWidgets('3 botões: o app termina antes da barra', (tester) async {
    final (rect, media) = await layout(tester, const EdgeInsets.only(top: 30, bottom: 48));
    expect(rect, const Rect.fromLTRB(0, 0, 400, 752));
    expect((media.padding.bottom, media.padding.top, media.size.height), (0, 30, 752));
  });
  testWidgets('gestos: continua de ponta a ponta', (tester) async {
    final (rect, media) = await layout(tester, const EdgeInsets.only(top: 30, bottom: 24));
    expect(rect.height, 800);
    expect(media.padding.bottom, 24);
  });
  testWidgets('teclado aberto não desconta a barra duas vezes', (tester) async {
    final (_, media) = await layout(
      tester,
      const EdgeInsets.only(top: 30, bottom: 48),
      keyboard: const EdgeInsets.only(bottom: 300),
    );
    expect(media.viewInsets.bottom, 252);
  });
  testWidgets('deitado: botões ao lado; em tela cheia o recorte não encolhe o vídeo', (tester) async {
    expect((await layout(tester, const EdgeInsets.only(top: 24, right: 48))).$1.right, 352);
    expect((await layout(tester, const EdgeInsets.only(left: 48))).$1.width, 400);
  });
}
