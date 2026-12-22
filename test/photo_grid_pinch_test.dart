import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/analysis.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/analysis/photo_grid.dart';

void main() {
  testWidgets('pinça abrindo os dedos diminui as colunas e salva', (tester) async {
    final app = AppState.instance;
    app.updateSettings(app.settings.copyWith(galleryColumns: 4));
    final items = [
      for (var i = 0; i < 40; i++) AnalysisItem(path: '/f$i.jpg', size: 1, modified: DateTime(2026, 12, 1)),
    ];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: PhotoGrid(
            items: items,
            controller: ScrollController(),
            header: const SizedBox(),
            tile: (_, _) => const ColoredBox(color: Colors.red),
            onNearEnd: () {},
            byDate: true,
            total: 40,
            onNeed: (_) {},
          ),
        ),
      ),
    );
    final a = await tester.startGesture(const Offset(150, 300), pointer: 1);
    final b = await tester.startGesture(const Offset(250, 300), pointer: 2);
    await a.moveTo(const Offset(50, 300));
    await b.moveTo(const Offset(350, 300));
    await a.up();
    await b.up();
    await tester.pump();
    expect(app.settings.galleryColumns, 3);
  });
}
