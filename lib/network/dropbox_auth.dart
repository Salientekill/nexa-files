import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../core/apps.dart';
import '../l10n/l10n.dart';
import 'google_auth.dart' show TokenSource;
import 'net_util.dart';

// Login no Dropbox: OAuth com PKCE e retorno em 127.0.0.1, igual ao Drive no computador —
// funciona no Android e no desktop sem SDK e sem segredo no app (cliente público).
// O refresh token vai para o cofre do sistema (ServerPasswords) no lugar da senha.
//
// Para o login funcionar, o dono do app precisa registrar um app em
// https://www.dropbox.com/developers/apps (acesso "Full Dropbox"), ativar as permissões
// account_info.read, files.metadata.read, files.metadata.write, files.content.read e
// files.content.write, cadastrar o Redirect URI http://localhost:53682/ e compilar com
// --dart-define=DROPBOX_APP_KEY=<app key> (ou secret do GitHub Actions, como a chave do Drive).

const _appKey = String.fromEnvironment('DROPBOX_APP_KEY');
const _redirect = 'http://localhost:53682/';
const _scopes = 'account_info.read files.metadata.read files.metadata.write files.content.read files.content.write';

class DropboxAuthException implements Exception {
  const DropboxAuthException(this.message, {this.revoked = false});
  final String message;

  /// A autorização salva não vale mais (revogada ou expirada): só aí vale apagá-la e pedir login.
  final bool revoked;
  @override
  String toString() => message;
}

/// Login interativo. Devolve a credencial a guardar no cofre (o refresh token).
Future<String> dropboxSignIn() async {
  if (_appKey.isEmpty) throw DropboxAuthException(currentL10n.networkDropboxNoKey);
  final HttpServer server;
  try {
    // "localhost" pode resolver para IPv6: escuta nas duas pilhas (o state confere quem chama).
    server = await HttpServer.bind(InternetAddress.anyIPv6, 53682);
  } on SocketException {
    throw DropboxAuthException(currentL10n.networkDropboxLoginIncomplete);
  }
  try {
    final verifier = randomToken(64);
    final state = randomToken(24);
    final challenge = base64Url.encode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');
    await openUrl(
      Uri.https('www.dropbox.com', '/oauth2/authorize', {
        'client_id': _appKey,
        'redirect_uri': _redirect,
        'response_type': 'code',
        'scope': _scopes,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'token_access_type': 'offline', // garante o refresh token
        'state': state,
      }).toString(),
    );
    final code = await _awaitRedirect(server, state).timeout(
      const Duration(minutes: 5),
      onTimeout: () => throw DropboxAuthException(currentL10n.networkDropboxLoginIncomplete),
    );
    final j = await _tokenRequest({
      'grant_type': 'authorization_code',
      'code': code,
      'code_verifier': verifier,
      'redirect_uri': _redirect,
      'client_id': _appKey,
    });
    final refresh = j['refresh_token'] as String?;
    if (refresh == null) throw DropboxAuthException(currentL10n.networkDropboxNoAuthorization);
    return refresh;
  } finally {
    await server.close(force: true);
  }
}

/// Fonte de tokens a partir da credencial salva por [dropboxSignIn].
TokenSource dropboxTokens(String credential) {
  String? token;
  var expires = DateTime(0);
  return ({String? stale}) async {
    if (token != null && token != stale && DateTime.now().isBefore(expires)) return token!;
    if (_appKey.isEmpty) throw DropboxAuthException(currentL10n.networkDropboxNoKey);
    final j = await _tokenRequest({'grant_type': 'refresh_token', 'refresh_token': credential, 'client_id': _appKey});
    token = j['access_token'] as String;
    expires = DateTime.now().add(Duration(seconds: (j['expires_in'] as num? ?? 14400).toInt() - 60));
    return token!;
  };
}

Future<String> _awaitRedirect(HttpServer server, String state) async {
  await for (final req in server) {
    final q = req.uri.queryParameters;
    if (q['state'] != state) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      continue; // favicon e afins
    }
    final ok = q['code'] != null;
    req.response.headers.contentType = ContentType.html;
    req.response.write(
      '<meta charset="utf-8"><body style="font-family:sans-serif;text-align:center;padding:48px">'
      '<h2>${ok ? currentL10n.networkGoogleLoginDonePage : currentL10n.networkGoogleLoginCanceledPage}</h2>',
    );
    await req.response.close();
    if (!ok) {
      throw DropboxAuthException(
        currentL10n.networkDropboxLoginCanceled(q['error'] ?? currentL10n.networkGoogleNoCode),
      );
    }
    return q['code']!;
  }
  throw DropboxAuthException(currentL10n.networkDropboxLoginIncomplete);
}

Future<Map<String, dynamic>> _tokenRequest(Map<String, String> form) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.postUrl(Uri.https('api.dropboxapi.com', '/oauth2/token'));
    req.headers.contentType = ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
    req.write(Uri(queryParameters: form).query);
    final res = await req.close();
    final text = await utf8.decoder.bind(res).join();
    Map<String, dynamic>? j;
    try {
      j = jsonDecode(text) as Map<String, dynamic>;
    } on Object {
      // proxy/portal cativo devolvendo HTML: trata como erro comum, não como login inválido
    }
    if (res.statusCode != 200 || j == null) {
      // invalid_grant: acesso revogado ou refresh token vencido.
      if (j?['error'] == 'invalid_grant') {
        throw DropboxAuthException(currentL10n.networkDropboxSignInAgain, revoked: true);
      }
      throw DropboxAuthException('Dropbox: ${j?['error'] ?? 'HTTP ${res.statusCode}'}');
    }
    return j;
  } finally {
    client.close();
  }
}
