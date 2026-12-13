import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/vault.dart';
import '../../l10n/l10n.dart';

/// Destrancar o cofre com digital: a chave mestra fica no Keystore do Android (flutter_secure_storage)
/// junto com a identidade do cofre, e só é lida depois da digital confirmada.
class VaultBiometric {
  static const _storage = FlutterSecureStorage();
  static const _name = 'nexa_vault_master_key';
  static final _auth = LocalAuthentication();

  static Future<bool> available() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
    } on Object {
      return false;
    }
  }

  static Future<bool> enabled() async {
    try {
      return await _storage.containsKey(key: _name);
    } on Object {
      return false;
    }
  }

  static Future<void> enable(String vaultDir, Uint8List key) =>
      _storage.write(key: _name, value: '${vaultIdentity(vaultDir)}:${base64.encode(key)}');

  static Future<void> disable() => _storage.delete(key: _name);

  /// Pede a digital e devolve a chave, ou null (cancelou, falhou ou a chave é de outro cofre).
  static Future<Uint8List?> unlock(String vaultDir) async {
    try {
      final ok = await _auth.authenticate(localizedReason: currentL10n.vaultBiometricReason, biometricOnly: true);
      if (!ok) return null;
      final stored = await _storage.read(key: _name);
      final sep = stored?.indexOf(':') ?? -1;
      if (stored == null || sep < 0) return null;
      if (stored.substring(0, sep) != vaultIdentity(vaultDir)) {
        await disable(); // cofre recriado: a chave antiga não serve mais
        return null;
      }
      return base64.decode(stored.substring(sep + 1));
    } on Object {
      return null;
    }
  }
}
