import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/apps.dart';
import '../l10n/l10n.dart';
import 'net_util.dart';

// Login no Google para o Drive. Android: Google Play Services (google_sign_in), sem segredo no app.
// Windows: OAuth de "app instalado" com PKCE e retorno em 127.0.0.1; o refresh token vai para o
// cofre do sistema (ServerPasswords) no lugar da senha.

const driveScope = 'https://www.googleapis.com/auth/drive';
const _webClientId = '1010863678170-rvg052am4dl0qciru1jbm63ft962mqq0.apps.googleusercontent.com';
const _desktopClientId = '1010863678170-1ltqdbr8vqpteop10vmtnocub3f1sda8.apps.googleusercontent.com';
// O Google não trata o segredo de app para computador como secreto, mas ele fica fora do repositório:
// vem de --dart-define-from-file=secrets.json (local) ou do secret do GitHub Actions.
const _desktopSecret = String.fromEnvironment('GDRIVE_DESKTOP_SECRET');

/// Devolve um access token válido; [stale] é o token que acabou de levar 401 (força renovar).
typedef TokenSource = Future<String> Function({String? stale});

class GoogleAuthException implements Exception {
  const GoogleAuthException(this.message, {this.revoked = false});
  final String message;

  /// A autorização salva não vale mais (revogada ou expirada): só aí vale apagá-la e pedir login.
  final bool revoked;
  @override
  String toString() => message;
}

Future<void>? _init;
Future<void> _ensureInit() =>
    _init ??= GoogleSignIn.instance.initialize(serverClientId: _webClientId).catchError((Object e) {
      _init = null; // falha passageira não pode travar o Drive até reabrir o app
      throw e;
    });

/// Login interativo. Devolve a credencial a guardar no cofre ('' no Android, onde o Play Services guarda).
Future<String> googleSignIn() async {
  if (Platform.isAndroid) {
    await _ensureInit();
    await GoogleSignIn.instance.authorizationClient.authorizeScopes(const [driveScope]);
    return '';
  }
  if (_desktopSecret.isEmpty) throw GoogleAuthException(currentL10n.networkGoogleNoKey);
  return _desktopLogin();
}

/// Fonte de tokens a partir da credencial salva por [googleSignIn].
TokenSource googleTokens(String credential) {
  if (Platform.isAndroid) {
    return ({String? stale}) async {
      await _ensureInit();
      final client = GoogleSignIn.instance.authorizationClient;
      if (stale != null) await client.clearAuthorizationToken(accessToken: stale);
      final a =
          await client.authorizationForScopes(const [driveScope]) ?? await client.authorizeScopes(const [driveScope]);
      return a.accessToken;
    };
  }
  String? token;
  var expires = DateTime(0);
  return ({String? stale}) async {
    if (token != null && token != stale && DateTime.now().isBefore(expires)) return token!;
    final j = await _tokenRequest({
      'grant_type': 'refresh_token',
      'refresh_token': credential,
      'client_id': _desktopClientId,
      'client_secret': _desktopSecret,
    });
    token = j['access_token'] as String;
    expires = DateTime.now().add(Duration(seconds: (j['expires_in'] as num? ?? 3600).toInt() - 60));
    return token!;
  };
}

Future<String> _desktopLogin() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  try {
    final redirect = 'http://127.0.0.1:${server.port}';
    final verifier = randomToken(64);
    final state = randomToken(24);
    final challenge = base64Url.encode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');
    await openUrl(
      Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': _desktopClientId,
        'redirect_uri': redirect,
        'response_type': 'code',
        'scope': driveScope,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'access_type': 'offline',
        'prompt': 'consent', // garante o refresh token mesmo em um segundo login
        'state': state,
      }).toString(),
    );
    final code = await _awaitRedirect(server, state).timeout(
      const Duration(minutes: 5),
      onTimeout: () => throw GoogleAuthException(currentL10n.networkGoogleLoginIncomplete),
    );
    final j = await _tokenRequest({
      'grant_type': 'authorization_code',
      'code': code,
      'code_verifier': verifier,
      'redirect_uri': redirect,
      'client_id': _desktopClientId,
      'client_secret': _desktopSecret,
    });
    final refresh = j['refresh_token'] as String?;
    if (refresh == null) throw GoogleAuthException(currentL10n.networkGoogleNoAuthorization);
    return refresh;
  } finally {
    await server.close(force: true);
  }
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
      throw GoogleAuthException(currentL10n.networkGoogleLoginCanceled(q['error'] ?? currentL10n.networkGoogleNoCode));
    }
    return q['code']!;
  }
  throw GoogleAuthException(currentL10n.networkGoogleLoginIncomplete);
}

Future<Map<String, dynamic>> _tokenRequest(Map<String, String> form) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.postUrl(Uri.https('oauth2.googleapis.com', '/token'));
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
      // invalid_grant: acesso revogado ou expirado (app em modo de teste expira em 7 dias).
      if (j?['error'] == 'invalid_grant') {
        throw GoogleAuthException(currentL10n.networkGoogleSignInAgain, revoked: true);
      }
      throw GoogleAuthException('Google: ${j?['error'] ?? 'HTTP ${res.statusCode}'}');
    }
    return j;
  } finally {
    client.close();
  }
}
