import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/l10n/app_localizations.dart';
import 'package:nexa_files/ui/tools/folder_compare_page.dart';
import 'package:nexa_files/core/folder_compare.dart';
import 'package:nexa_files/core/fs.dart';
import 'package:nexa_files/core/transfer.dart';

void main() {
  late Directory tmp;
  late String a, b;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nexa_cmp');
    a = joinPath(tmp.path, 'A');
    b = joinPath(tmp.path, 'B');
    Directory(a).createSync();
    Directory(b).createSync();
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  void put(String root, String rel, String content) {
    final f = File(rel.split('/').fold(root, joinPath));
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(content);
  }

  String read(String root, String rel) => File(rel.split('/').fold(root, joinPath)).readAsStringSync();

  test('separa só em A, só em B, diferentes e iguais', () {
    put(a, 'igual.txt', 'abc');
    put(b, 'igual.txt', 'abc');
    put(a, 'tamanho.txt', 'abc');
    put(b, 'tamanho.txt', 'abcd');
    put(a, 'soA.txt', '1');
    put(b, 'soB.txt', '22');
    final r = compareFolders(a, b);
    expect(r.same, 1);
    expect(r.sameBytes, 3);
    expect([for (final d in r.different) d.rel], ['tamanho.txt']);
    expect([for (final o in r.onlyA) o.rel], ['soA.txt']);
    expect([for (final o in r.onlyB) o.rel], ['soB.txt']);
    expect(r.onlyB.single.bytes, 2);
    expect(r.identical, isFalse);
    expect(r.contentChecked, isFalse);
  });

  test('pasta que falta inteira vira um item só, com a contagem dos arquivos', () {
    put(a, 'Viagem/1.jpg', '111');
    put(a, 'Viagem/2.jpg', '22');
    put(a, 'Viagem/Dia 2/3.jpg', '3');
    put(a, 'Casa/4.jpg', '4');
    put(b, 'Casa/outra.jpg', 'x');
    final r = compareFolders(a, b);
    expect(r.onlyA.length, 2);
    final viagem = r.onlyA.firstWhere((o) => o.rel == 'Viagem');
    expect(viagem.dir, isTrue);
    expect(viagem.files, 3);
    expect(viagem.bytes, 6);
    final casa = r.onlyA.firstWhere((o) => o.rel == 'Casa/4.jpg');
    expect(casa.dir, isFalse);
    expect(FolderComparison.filesOf(r.onlyA), 4);
    expect(FolderComparison.bytesOf(r.onlyA), 7);
  });

  test('conferir conteúdo acha arquivo do mesmo tamanho com bytes diferentes', () {
    put(a, 'foto.jpg', 'AAAA');
    put(b, 'foto.jpg', 'AAAB');
    put(a, 'ok.jpg', 'same');
    put(b, 'ok.jpg', 'same');
    expect(compareFolders(a, b).identical, isTrue, reason: 'pelo tamanho, parecem iguais');
    final deep = compareFolders(a, b, deep: true);
    expect(deep.contentChecked, isTrue);
    expect([for (final d in deep.different) d.rel], ['foto.jpg']);
    expect(deep.same, 1);
  });

  test('nome que só muda em maiúsculas é o mesmo arquivo', () {
    put(a, 'DCIM/Foto.JPG', 'abc');
    put(b, 'dcim/foto.jpg', 'abc');
    final r = compareFolders(a, b);
    expect(r.identical, isTrue);
  });

  test('lixeira e cofre do app ficam de fora', () {
    put(a, '$trashFolderName/x.bin', 'lixo');
    put(a, '$vaultFolderName/vault.json', '{}');
    put(a, 'doc.txt', 'a');
    put(b, 'doc.txt', 'a');
    expect(compareFolders(a, b).identical, isTrue);
  });

  test('links não são seguidos', () {
    if (Platform.isWindows) return;
    put(a, 'doc.txt', 'a');
    put(b, 'doc.txt', 'a');
    Link(joinPath(a, 'laço')).createSync(a);
    expect(compareFolders(a, b).identical, isTrue);
  });

  test('copyPlan grava na pasta que já existe, com o nome real dela', () {
    put(a, 'DCIM/nova.jpg', '1');
    put(a, 'raiz.txt', '2');
    put(b, 'dcim/velha.jpg', '3');
    final r = compareFolders(a, b);
    final plan = copyPlan(r.onlyA, a, b, r.dirsB);
    expect(plan.keys, unorderedEquals([b, joinPath(b, 'dcim')]));
    expect(plan[joinPath(b, 'dcim')], [joinPath(joinPath(a, 'DCIM'), 'nova.jpg')]);
  });

  test('copiar o que falta completa o outro lado e nunca sobrescreve', () async {
    put(a, 'Viagem/1.jpg', '111');
    put(a, 'Viagem/Dia 2/3.jpg', '3');
    put(a, 'Casa/4.jpg', '4');
    put(a, 'diferente.txt', 'versão A');
    put(b, 'Casa/outra.jpg', 'x');
    put(b, 'diferente.txt', 'versão B mais longa');
    final r = compareFolders(a, b);
    final plan = copyPlan(r.onlyA, a, b, r.dirsB);
    // Alguém cria o arquivo depois da comparação: a cópia pula, não grava por cima.
    put(b, 'Casa/4.jpg', 'novo');
    final task = CopyMissingTask(plan, to: b);
    await task.run();
    expect(task.state, TransferState.done);
    expect(task.errors, isEmpty);
    expect(read(b, 'Viagem/1.jpg'), '111');
    expect(read(b, 'Viagem/Dia 2/3.jpg'), '3');
    expect(read(b, 'Casa/4.jpg'), 'novo');
    expect(read(b, 'diferente.txt'), 'versão B mais longa');
    expect(task.progress, 1);
    final after = compareFolders(a, b);
    expect(after.onlyA, isEmpty);
    expect([for (final d in after.different) d.rel], unorderedEquals(['diferente.txt', 'Casa/4.jpg']));
  });

  test('pasta de destino apagada depois da comparação vira erro, o resto segue', () async {
    put(a, 'Sub/x.txt', 'x');
    put(a, 'y.txt', 'y');
    put(b, 'Sub/z.txt', 'z');
    final r = compareFolders(a, b);
    final plan = copyPlan(r.onlyA, a, b, r.dirsB);
    Directory(joinPath(b, 'Sub')).deleteSync(recursive: true);
    final task = CopyMissingTask(plan, to: b);
    await task.run();
    expect(task.errors, hasLength(1));
    expect(read(b, 'y.txt'), 'y');
    expect(Directory(joinPath(b, 'Sub')).existsSync(), isFalse, reason: 'não recria a pasta que o usuário apagou');
  });

  testWidgets('a tela mostra o que falta de cada lado e o que mudou', (tester) async {
    put(a, 'Viagem/1.jpg', '111');
    put(a, 'igual.txt', 'x');
    put(b, 'igual.txt', 'x');
    put(b, 'nota.txt', 'b');
    put(a, 'mudou.txt', 'a');
    put(b, 'mudou.txt', 'bb');
    tester.view.physicalSize = const Size(1080, 4000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FolderComparePage(a: a, b: b),
      ),
    );
    // A comparação roda num isolate: espera de verdade, fora do relógio falso do teste.
    for (var i = 0; i < 50 && find.byType(LinearProgressIndicator).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.textContaining('Só em A'), findsOneWidget);
    expect(find.textContaining('Só em B'), findsOneWidget);
    expect(find.text('Copiar para B'), findsOneWidget);
    expect(find.text('Copiar para A'), findsOneWidget);
    expect(find.text('Viagem'), findsOneWidget);
    expect(find.text('nota.txt'), findsOneWidget);
    expect(find.textContaining('Mesmo nome, conteúdo diferente'), findsOneWidget);
    expect(find.text('Conferir conteúdo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('pasta raiz que não dá para ler é erro, não uma pasta vazia', () {
    expect(() => compareFolders(a, joinPath(tmp.path, 'cartao_removido')), throwsA(isA<String>()));
  });

  test('subpasta sem permissão fica de fora dos dois lados', () {
    final t = DateTime(2024);
    final ta = FolderTree(
      {'Android/data/app/x.db': (size: 1, modified: t), 'ok.txt': (size: 1, modified: t)},
      {'Android', 'Android/data', 'Android/data/app'},
    );
    final tb = FolderTree({'ok.txt': (size: 1, modified: t)}, {'Android', 'Android/data'}, {'Android/data'});
    final r = compareTrees(ta, tb);
    expect(r.identical, isTrue);
    expect(r.same, 1);
  });

  test('arquivo de um lado e pasta do outro vai para diferentes e não é copiado', () {
    put(a, 'Fotos', 'sou arquivo');
    put(b, 'Fotos/1.jpg', '1');
    put(b, 'Fotos/2.jpg', '2');
    put(b, 'outra.txt', 'x');
    final r = compareFolders(a, b);
    expect(r.onlyA, isEmpty);
    expect([for (final o in r.onlyB) o.rel], ['outra.txt']);
    final d = r.different.single;
    expect(d.rel, 'Fotos');
    expect(d.a, isNotNull);
    expect(d.b, isNull);
  });

  test('conferência byte a byte informa o andamento por par', () {
    put(a, '1.txt', 'abc');
    put(b, '1.txt', 'abc');
    put(a, '2.txt', 'xyz');
    put(b, '2.txt', 'xyw');
    put(a, '3.txt', 'a');
    put(b, '3.txt', 'ab');
    final calls = <(int, int)>[];
    final r = compareTrees(
      FolderTree.scan(a),
      FolderTree.scan(b),
      sameContent: (x, y) => read(a, x) == read(b, y),
      onContent: (done, total) => calls.add((done, total)),
    );
    expect(calls, [(1, 2), (2, 2)]);
    expect(r.same, 1);
    expect(r.different.length, 2);
  });
}
