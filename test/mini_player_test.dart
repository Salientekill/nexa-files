import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/play_queue.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/ui/viewers/mini_player.dart';
import 'package:nexa_files/ui/viewers/now_playing.dart';
import 'package:video_player/video_player.dart';

void main() {
  testWidgets('mini player aparece por cima do navegador, sem depender de um Overlay', (tester) async {
    final np = NowPlaying.instance;
    np.queue = PlayQueue(const ['/m/um.mp3', '/m/dois.mp3'], 0);
    np.ctrl = VideoPlayerController.networkUrl(Uri.parse('http://localhost/um.mp3'));
    addTearDown(() {
      np.queue = null;
      np.ctrl = null;
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, child) => MiniPlayerHost(child: child!),
        home: const Text('início'),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('um'), findsOneWidget);
    for (final label in ['Tocar', 'Próxima', 'Parar música']) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    await tester.longPress(find.bySemanticsLabel('Parar música'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
