// Teste de integração: precisa de um servidor SFTP em NEXA_SFTP_HOST:NEXA_SFTP_PORT com uma pasta docs/nota.txt.
// Sem as variáveis, é pulado — assim não quebra o CI.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/network/sftp_webdav.dart';

void main() {
  final host = Platform.environment['NEXA_SFTP_HOST'];
  final port = int.tryParse(Platform.environment['NEXA_SFTP_PORT'] ?? '');

  test('SFTP: identidade do servidor, listar, enviar, baixar, pasta e exclusão', () async {
    final tmp = Directory.systemTemp.createTempSync('sftp_');
    String? seen;
    final fs = await SftpFs.connect(
      host: host!,
      port: port,
      user: 'teste',
      password: 'segredo',
      checkHostKey: (fp) {
        seen = fp;
        return true;
      },
    );
    try {
      expect(seen, matches(RegExp(r'^(ssh-|rsa|ecdsa).* (MD5|SHA256):')));
      expect((await fs.list('/docs')).single.name, 'nota.txt');

      await fs.mkdir('/enviados');
      final local = File('${tmp.path}/relatório.txt')..writeAsStringSync('via sftp');
      await fs.upload(local.path, '/enviados');
      final sent = (await fs.list('/enviados')).single;
      expect(sent.size, local.lengthSync());

      await fs.download(sent, tmp.path);
      expect(File('${tmp.path}/relatório (1).txt').readAsStringSync(), 'via sftp');

      await fs.delete(sent);
      await fs.delete((await fs.list('/')).firstWhere((e) => e.name == 'enviados'));
      expect((await fs.list('/')).map((e) => e.name), isNot(contains('enviados')));
    } finally {
      await fs.close();
      tmp.deleteSync(recursive: true);
    }
    // Recusar a chave do servidor deve impedir a conexão.
    await expectLater(
      SftpFs.connect(host: host, port: port, user: 'teste', password: 'segredo', checkHostKey: (_) => false),
      throwsA(anything),
    );
  }, skip: host == null ? 'defina NEXA_SFTP_HOST/NEXA_SFTP_PORT para rodar' : false);
}
