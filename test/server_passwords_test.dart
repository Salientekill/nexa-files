import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/network/server_passwords.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ftp = RemoteServer(kind: RemoteKind.ftp, host: 'nas', user: 'ana', ftpSecurity: 'ftps');

  test('a migração roda fora da abertura, mas a leitura espera por ela', () async {
    FlutterSecureStorage.setMockInitialValues({'srv:ftp://ana@nas:21': 'antiga'});
    // Como no main: sem await. A leitura logo em seguida já vê a senha na chave nova.
    ServerPasswords.migrate([ftp]).ignore();
    expect(await ServerPasswords.read(ftp), 'antiga');
    expect(await const FlutterSecureStorage().read(key: 'srv:ftp://ana@nas:21'), isNull);
  });

  test('senha gravada logo após abrir não é sobrescrita pela migração', () async {
    FlutterSecureStorage.setMockInitialValues({'srv:ftp://ana@nas:21': 'antiga'});
    ServerPasswords.migrate([ftp]).ignore();
    await ServerPasswords.save(ftp, 'nova');
    expect(await ServerPasswords.read(ftp), 'nova');
  });
}
