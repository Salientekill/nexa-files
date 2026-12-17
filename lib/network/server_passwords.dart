import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/app_state.dart';

/// Senhas de servidores no cofre do sistema (Keystore no Android, DPAPI no Windows), nunca no
/// settings.json. Chave = tipo/usuário/host/porta: editar o servidor invalida a senha salva.
class ServerPasswords {
  static const _storage = FlutterSecureStorage();

  static String _address(RemoteServer s) => '${s.user}@${s.hostPort}';

  // No FTP a criptografia faz parte da chave: um servidor importado sem TLS não reaproveita (e envia em texto
  // puro) a senha salva para a conexão segura.
  static String _key(RemoteServer s) =>
      'srv:${s.kind.name}${s.kind == RemoteKind.ftp ? '+${s.ftpSecurity}' : ''}://${_address(s)}';

  static Future<void>? _migration;

  /// Até a 1.7 a chave do FTP não dizia a criptografia: passa a senha para a do servidor já salvo e apaga a antiga.
  /// Roda fora do caminho da abertura (o primeiro acesso ao Keystore custa caro); [read] e [save] esperam por ela.
  static Future<void> migrate(List<RemoteServer> servers) => _migration = _migrate(servers);

  static Future<void> _migrate(List<RemoteServer> servers) async {
    for (final s in servers.where((s) => s.kind == RemoteKind.ftp)) {
      final old = 'srv:ftp://${_address(s)}';
      try {
        final password = await _storage.read(key: old);
        if (password == null) continue;
        await _storage.write(key: _key(s), value: password);
        await _storage.delete(key: old);
      } on Object {
        // cofre indisponível: a senha será pedida ao conectar
      }
    }
  }

  static Future<String?> read(RemoteServer s) async {
    try {
      await _migration;
      return await _storage.read(key: _key(s));
    } on Object {
      return null; // cofre indisponível/corrompido: pede a senha de novo
    }
  }

  static Future<void> save(RemoteServer s, String password) async {
    await _migration; // senão a migração ainda em curso gravaria a senha antiga por cima da nova
    await _storage.write(key: _key(s), value: password);
  }

  static Future<void> forget(RemoteServer s) => _storage.delete(key: _key(s));

  /// Chave privada (PEM/OpenSSH) do SFTP, guardada inteira no cofre; a senha dela fica em [save].
  static Future<String?> readKey(RemoteServer s) async {
    try {
      return await _storage.read(key: '${_key(s)}#key');
    } on Object {
      return null;
    }
  }

  static Future<void> saveKey(RemoteServer s, String pem) => _storage.write(key: '${_key(s)}#key', value: pem);

  static Future<void> forgetKey(RemoteServer s) => _storage.delete(key: '${_key(s)}#key');

  static const _ftpKey = 'ftp-server:password';

  /// Senha fixa do servidor FTP deste aparelho; '' = aleatória a cada início.
  static Future<String> readFtp() async {
    try {
      return await _storage.read(key: _ftpKey) ?? '';
    } on Object {
      return '';
    }
  }

  static Future<void> saveFtp(String password) =>
      password.isEmpty ? _storage.delete(key: _ftpKey) : _storage.write(key: _ftpKey, value: password);
}
