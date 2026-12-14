import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/network/device_link.dart';
import 'package:nexa_files/network/nearby_share.dart';
import 'package:nexa_files/ui/network/device_link_gate.dart';
import 'package:nexa_files/ui/network/remote_browser_page.dart';

void main() {
  testWidgets('conectar, voltar e conectar de novo só pede permissão uma vez; se o dono parar, pede outra', (t) async {
    HttpOverrides.global = null; // rede de verdade, no próprio aparelho
    late Directory root;
    late LinkHost host;
    var asked = 0;
    await t.runAsync(() async {
      root = await Directory.systemTemp.createTemp('nexa_link');
      host = LinkHost(
        name: 'PC',
        ask: (_, _) async {
          asked++;
          return LinkPermit(root.path, canWrite: false);
        },
      );
      await host.start(udpPort: 0);
    });
    late BuildContext context;
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    Future<void> settle() async {
      for (var i = 0; i < 60; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> connectAndBack() async {
      connectToPeer(context, NearbyPeer('PC', '127.0.0.1', host.port!));
      for (var i = 0; i < 100 && find.byType(RemoteBrowserPage).evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(RemoteBrowserPage), findsOneWidget);
      await settle(); // a lista carrega
      Navigator.of(context).pop();
      await settle();
      expect(find.byType(RemoteBrowserPage), findsNothing);
    }

    await connectAndBack();
    await connectAndBack();
    expect(asked, 1);
    await t.runAsync(host.stopSharing);
    await connectAndBack();
    expect(asked, 2);

    await t.runAsync(() async {
      await host.hide();
      await host.stopSharing();
      await root.delete(recursive: true);
    });
  });
}
