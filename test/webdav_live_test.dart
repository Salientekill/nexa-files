// Teste de integração: precisa de um servidor WebDAV em NEXA_WEBDAV_URL (usuário teste / segredo123).
// Sem a variável, é pulado — assim não quebra o CI.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/network/remote_fs.dart';
import 'package:nexa_files/network/sftp_webdav.dart';

void main() {
  final url = Platform.environment['NEXA_WEBDAV_URL'];

  test('WebDAV: listar, enviar, baixar, criar pasta, excluir e senha errada', () async {
    final tmp = Directory.systemTemp.createTempSync('dav_');
    final fs = WebDavFs(url!, 'teste', 'segredo123');
    try {
      final root = await fs.list('/');
      expect(root.where((e) => e.isDir).map((e) => e.name), contains('docs'));
      final docs = await fs.list('/docs');
      expect(docs.single.name, 'nota.txt');

      await fs.mkdir('/enviados');
      final local = File('${tmp.path}/relatório final.txt')..writeAsStringSync('conteúdo com acento');
      await fs.upload(local.path, '/enviados');
      final sent = await fs.list('/enviados');
      expect(sent.single.name, 'relatório final.txt');

      await fs.download(sent.single, tmp.path);
      expect(File('${tmp.path}/relatório final (1).txt').readAsStringSync(), 'conteúdo com acento');

      await fs.delete(sent.single);
      await fs.delete((await fs.list('/')).firstWhere((e) => e.name == 'enviados'));
      expect((await fs.list('/')).map((e) => e.name), isNot(contains('enviados')));
    } finally {
      await fs.close();
      tmp.deleteSync(recursive: true);
    }
    await expectLater(WebDavFs(url, 'teste', 'errada').list('/'), throwsA(isA<HttpException>()));
  }, skip: url == null ? 'defina NEXA_WEBDAV_URL para rodar' : false);
}
