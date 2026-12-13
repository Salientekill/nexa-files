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

  test('um local = uma aba; pastas ficam nela; arrastar passa entre Início e as abas', () async {
    final download = '$internal${Platform.pathSeparator}Download';
    expect(ctrl.tabs, isEmpty);
    expect(nav.step(1), isNull, reason: 'só o Início: não há para onde arrastar');

    nav.openPlace(internal);
    expect(ctrl.atTop, isTrue);
    await ctrl.open(download);
    expect(ctrl.atTop, isFalse);
    expect(ctrl.tabs, hasLength(1));
    expect(ctrl.labelOf(ctrl.tab), 'Interno');

    nav.value = Nav.home;
    nav.openPlace(internal);
    expect(ctrl.tabs, hasLength(1), reason: 'volta para a aba que já existe');
    expect(ctrl.tab.path, download, reason: 'na pasta em que estava');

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

    ctrl
      ..closeTab(1)
      ..closeTab(0);
    expect(ctrl.tabs, isEmpty);
    nav.value = Nav.home;
    nav.value = Nav.files;
    expect(ctrl.tabs, hasLength(1), reason: 'abrir Arquivos sem abas cria a da pasta inicial');
  });
}
