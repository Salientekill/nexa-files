import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/vault.dart';
import '../../l10n/l10n.dart';

/// Destrancar o cofre com digital: a chave mestra fica cifrada por uma chave do Keystore que o próprio Android só
/// libera depois da digital (nem com root dá para pular a pergunta), junto com a identidade do cofre.
class VaultBiometric {
  // Sem segredo: só lembra que a digital está ligada, para não pedir o dedo à toa.
  static const _flags = FlutterSecureStorage();
  static const _flag = 'nexa_vault_biometric', _name = 'nexa_vault_key';
  // Até a 1.8 a chave ficava fora da proteção da digital; passa para o lugar novo na primeira vez que for usada.
  static const _oldName = 'nexa_vault_master_key';
  static final _auth = LocalAuthentication();

  // Ao criar a chave, o flutter_secure_storage 11.2 a deixa liberada até o app fechar (apesar do PerOperation):
  // nessa sessão a digital é pedida por aqui.
  static bool _justEnabled = false;

  // Espaço separado: um erro aqui não pode apagar as senhas dos servidores.
  static FlutterSecureStorage get _storage => FlutterSecureStorage(
    aOptions: AndroidOptions.biometric(
      storageNamespace: 'nexa_vault',
      enforceBiometrics: true,
      requireBiometricsPerOperation: true,
      biometricType: AndroidBiometricType.strongBiometricOnly,
      biometricPromptTitle: currentL10n.vaultTitle,
      biometricPromptSubtitle: currentL10n.vaultBiometricReason,
      biometricPromptNegativeButton: currentL10n.cancel,
    ),
  );

  static Future<bool> available() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _auth.getAvailableBiometrics()).contains(BiometricType.strong);
    } on Object {
      return false;
    }
  }

  static Future<bool> enabled() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _flags.containsKey(key: _flag) || await _flags.containsKey(key: _oldName);
    } on Object {
      return false;
    }
  }

  /// Entrou com a senha: a chave guardada do jeito antigo não faz mais falta.
  static Future<void> forgetOld() async {
    if (Platform.isAndroid) await _flags.delete(key: _oldName);
  }

  /// Pede a digital e guarda a chave. false se a pessoa cancelou ou o aparelho recusou.
  static Future<bool> enable(String vaultDir, Uint8List key) async {
    try {
      await _storage.write(key: _name, value: '${vaultIdentity(vaultDir)}:${base64.encode(key)}');
      _justEnabled = true;
      await _flags.write(key: _flag, value: '1');
      await _flags.delete(key: _oldName);
      return true;
    } on Object {
      return false;
    }
  }

  /// Sem a marca a chave não é mais usada; ela própria é trocada quando a digital for ligada de novo.
  static Future<void> disable() async {
    await _flags.delete(key: _flag);
    await _flags.delete(key: _oldName);
    try {
      await _storage.delete(key: _name);
    } on Object {
      // Digital cancelada ou removida do aparelho: a chave guardada continua inacessível sem ela.
    }
  }

  /// Pede a digital e devolve a chave, ou null (cancelou, falhou ou a chave é de outro cofre).
  static Future<Uint8List?> unlock(String vaultDir) async {
    try {
      final old = await _flags.containsKey(key: _flag) ? null : await _flags.read(key: _oldName);
      if ((_justEnabled || old != null) &&
          !await _auth.authenticate(localizedReason: currentL10n.vaultBiometricReason, biometricOnly: true)) {
        return null;
      }
      final stored = old ?? await _storage.read(key: _name);
      final sep = stored?.indexOf(':') ?? -1;
      if (stored == null || sep < 0 || stored.substring(0, sep) != vaultIdentity(vaultDir)) {
        await _flags.delete(key: _oldName);
        await _flags.delete(key: _flag); // cofre recriado ou digitais trocadas: a chave antiga não serve mais
        return null;
      }
      final key = base64.decode(stored.substring(sep + 1));
      // Se a pessoa cancelar aqui, a antiga continua valendo: quem só usa a digital não fica trancado para fora.
      if (old != null) await enable(vaultDir, key);
      return key;
    } on Object {
      return null;
    }
  }
}
