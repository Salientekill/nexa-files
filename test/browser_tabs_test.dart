import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/platform_bridge.dart';
import 'package:nexa_files/ui/browser/browser_controller.dart';
import 'package:nexa_files/ui/shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ctrl = BrowserController.instance;
  final nav = Nav.instance;
  late Directory dir;
  late String internal, card;

  setUpAll(() async {
    dir = Directory.systemTemp.createTempSync('nexa_tabs');
    internal = (Directory('${dir.path}${Platform.pathSeparator}interno')..createSync()).path;
    card = (Directory('${dir.path}${Platform.pathSeparator}cartao')..createSync()).path;
    Directory('$internal${Platform.pathSeparator}Download').createSync();
    AppState.instance.volumes = [
      StorageVolume(path: internal, label: 'Interno', total: 1, free: 1),
      StorageVolume(path: card, label: 'Cartão', total: 1, free: 1, removable: true),
    ];
  });
  tearDownAll(() => dir.deleteSync(recursive: true));

  test('tocar de novo em um local abre outra janela; arrastar passa entre Início e as abas', () async {
    final download = '$internal${Platform.pathSeparator}Download';
    expect(ctrl.tabs, isEmpty);
    expect(nav.step(1), isNull, reason: 'só o Início: não há para onde arrastar');

    nav.openPlace(internal);
    expect(ctrl.atTop, isTrue);
    await ctrl.open(download);
    expect(ctrl.atTop, isFalse);
    expect(ctrl.tabs, hasLength(1));
    expect(ctrl.labelOf(ctrl.tab), 'Download', reason: 'a aba mostra a pasta em que está');

    nav.value = Nav.home;
    nav.openPlace(internal);
    expect(ctrl.tabs, hasLength(2), reason: 'a primeira está em uma pasta: abre outra');
    expect((ctrl.tab.path, ctrl.labelOf(ctrl.tab)), (internal, 'Interno'));
    nav.value = Nav.home;
    nav.openPlace(internal);
    expect(ctrl.tabs, hasLength(2), reason: 'já há uma parada ali: não repete');
    ctrl.closeTab(1);
    expect(ctrl.tab.path, download, reason: 'a primeira continua onde estava');

    nav.openPlace(card);
    expect(ctrl.tabs, hasLength(2));
    expect(nav.step(1), isNull, reason: 'última aba');
    expect(nav.step(-1), isNotNull);
    expect(ctrl.tab.path, download);
    final undo = nav.step(-1);
    expect(nav.value, Nav.home);
    undo!();
    expect((nav.value, ctrl.tab.path), (Nav.files, download));

    nav.value = Nav.network;
    expect(nav.step(-1), isNull);

    nav.openFolder(card);
    expect(ctrl.tabs, hasLength(2), reason: 'mostra na aba que contém a pasta');
    expect(ctrl.index, 1);

    ctrl.closeWithin(card);
    expect(ctrl.tab.path, download, reason: 'cartão retirado: só a janela dele fecha');
    ctrl.closeTab(0);
    expect(ctrl.tabs, isEmpty);
    nav.value = Nav.home;
    nav.value = Nav.files;
    expect(ctrl.tabs, hasLength(1), reason: 'abrir Arquivos sem abas cria a da pasta inicial');
  });

  test('janelas em pastas diferentes de mesmo nome mostram a de cima', () {
    BrowserTab at(String p) => BrowserTab([internal, ...p.split('/')].join(Platform.pathSeparator));
    final a = at('DCIM/Camera'), b = at('Backup/Camera'), c = at('Music');
    final before = [...ctrl.tabs];
    ctrl.tabs
      ..clear()
      ..addAll([a, b, c]);
    expect([for (final t in ctrl.tabs) ctrl.labelOf(t)], ['DCIM/Camera', 'Backup/Camera', 'Music']);
    ctrl.tabs.remove(b);
    expect(ctrl.labelOf(a), 'Camera');
    ctrl.tabs
      ..clear()
      ..addAll(before);
  });
}
