import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../core/app_state.dart';
import '../core/apps.dart';
import '../core/notifications.dart';
import '../l10n/l10n.dart';
import 'google_auth.dart' show TokenSource;
import 'net_util.dart';

// Login no Dropbox e no OneDrive: OAuth com PKCE no navegador e retorno dentro do próprio aparelho, sem SDK e sem
// segredo no app. O refresh token vai para o cofre do sistema (ServerPasswords) no lugar da senha.
//
// As chaves abaixo identificam o Nexa, não dão acesso a nada sozinhas e aparecem no endereço do login: podem ficar no
// código. Vazia, o serviço não aparece em "Novo servidor".
//
// Dropbox: https://www.dropbox.com/developers/apps, "Full Dropbox", redirecionamento http://localhost:53682/ e as
// permissões de [dropboxApp].
// OneDrive: https://entra.microsoft.com, Registros de aplicativo, contas pessoais e de qualquer organização, plataforma
// "Aplicativos móveis e de desktop" com http://localhost e as permissões de [oneDriveApp].

class CloudApp {
  const CloudApp({
    required this.name,
    required this.key,
    required this.authorize,
    required this.token,
    required this.scopes,
    this.port = 0,
    this.extra = const {},
  });

  final String name, key, authorize, token, scopes;

  /// Porta do retorno: 0 = qualquer uma livre. O Dropbox só aceita o endereço exato que foi registrado.
  final int port;
  final Map<String, String> extra;

  bool get available => key.isNotEmpty;
}

const dropboxApp = CloudApp(
  name: 'Dropbox',
  key: String.fromEnvironment('DROPBOX_APP_KEY', defaultValue: 'pc74ogxfj1uae2f'),
  authorize: 'https://www.dropbox.com/oauth2/authorize',
  token: 'https://api.dropboxapi.com/oauth2/token',
  scopes: 'account_info.read files.metadata.read files.metadata.write files.content.read files.content.write',
  port: 53682,
  extra: {'token_access_type': 'offline'}, // garante o refresh token
);

const oneDriveApp = CloudApp(
  name: 'OneDrive',
  key: String.fromEnvironment('ONEDRIVE_CLIENT_ID'),
  authorize: 'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
  token: 'https://login.microsoftonline.com/common/oauth2/v2.0/token',
  scopes: 'offline_access User.Read Files.ReadWrite',
  extra: {'prompt': 'select_account'}, // quem tem mais de uma conta escolhe
);

/// O app do serviço que entra pelo navegador; null para os outros servidores.
CloudApp? cloudAppOf(RemoteKind kind) => switch (kind) {
  RemoteKind.dropbox => dropboxApp,
  RemoteKind.onedrive => oneDriveApp,
  _ => null,
};

class CloudAuthException implements Exception {
  const CloudAuthException(this.message, {this.revoked = false});
  final String message;

  /// A autorização salva não vale mais (revogada ou expirada): só aí vale apagá-la e pedir login.
  final bool revoked;
  @override
  String toString() => message;
}

/// Só este aparelho alcança o retorno. "localhost" pode virar 127.0.0.1 ou ::1, conforme o navegador.
Future<List<HttpServer>> _listen(CloudApp app) async {
  final HttpServer v4;
  try {
    v4 = await HttpServer.bind(InternetAddress.loopbackIPv4, app.port);
  } on SocketException {
    throw CloudAuthException(currentL10n.networkCloudPortBusy(app.name));
  }
  try {
    return [v4, await HttpServer.bind(InternetAddress.loopbackIPv6, v4.port)];
  } on SocketException {
    return [v4]; // aparelho sem IPv6
  }
}

/// Login interativo. Devolve a credencial a guardar no cofre (o refresh token).
Future<String> cloudSignIn(CloudApp app, {Future<void> Function(String url) open = openUrl}) async {
  final l = currentL10n;
  if (!app.available) throw CloudAuthException(l.networkCloudNoKey(app.name));
  final servers = await _listen(app);
  // Com o navegador na frente, o Android congela o app em segundos, e a volta do login ficaria sem resposta.
  final notice = Notifications.newId();
  await Notifications.show(
    notice,
    title: l.networkCloudSigningIn(app.name),
    text: l.networkCloudUseBrowser,
    ongoing: true,
  );
  try {
    final redirect = 'http://localhost:${servers.first.port}${app.port == 0 ? '' : '/'}';
    final verifier = randomToken(64), state = randomToken(24);
    final challenge = base64Url.encode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');
    final code = _awaitCode(app, servers, state);
    code.ignore(); // se abrir o navegador falhar, ninguém mais espera por ele
    await open(
      Uri.parse(app.authorize)
          .replace(
            queryParameters: {
              'client_id': app.key,
              'redirect_uri': redirect,
              'response_type': 'code',
              'scope': app.scopes,
              'code_challenge': challenge,
              'code_challenge_method': 'S256',
              'state': state,
              ...app.extra,
            },
          )
          .toString(),
    );
    final j = await _tokenRequest(app, {
      'grant_type': 'authorization_code',
      'code': await code.timeout(
        const Duration(minutes: 5),
        onTimeout: () => throw CloudAuthException(l.networkCloudLoginIncomplete(app.name)),
      ),
      'code_verifier': verifier,
      'redirect_uri': redirect,
    });
    return j['refresh_token'] as String? ?? (throw CloudAuthException(l.networkCloudNoAuthorization(app.name)));
  } finally {
    for (final s in servers) {
      await s.close(force: true);
    }
    await Notifications.cancel(notice);
  }
}

Future<String> _awaitCode(CloudApp app, List<HttpServer> servers, String state) {
  final done = Completer<String>();
  Future<void> answer(HttpRequest req) async {
    final q = req.uri.queryParameters, res = req.response;
    if (q['state'] != state || done.isCompleted) {
      res.statusCode = HttpStatus.notFound; // favicon e afins
      return res.close().then<void>((_) {});
    }
    final code = q['code'];
    res.headers.contentType = ContentType.html;
    res.write(
      '<meta charset="utf-8"><meta name="viewport" content="width=device-width">'
      '<body style="font-family:sans-serif;text-align:center;padding:48px">'
      '<h2>${code != null ? currentL10n.networkGoogleLoginDonePage : currentL10n.networkGoogleLoginCanceledPage}</h2>',
    );
    await res.close().then<void>((_) {}, onError: (_) {}); // a página chega antes de o servidor fechar
    if (done.isCompleted) return;
    code != null
        ? done.complete(code)
        : done.completeError(CloudAuthException(currentL10n.networkCloudLoginCanceled(app.name)));
  }

  for (final s in servers) {
    s.listen((req) => answer(req).ignore(), onError: (_) {});
  }
  return done.future;
}

/// Fonte de tokens a partir da credencial de [cloudSignIn]. A Microsoft troca o refresh token a cada uso: [onRotate]
/// guarda o novo, senão o login venceria em 90 dias mesmo com uso diário.
TokenSource cloudTokens(CloudApp app, String credential, {Future<void> Function(String credential)? onRotate}) {
  String? token;
  var refresh = credential, expires = DateTime(0);
  Future<String>? asking; // pedidos ao mesmo tempo dividem a mesma renovação
  Future<String> renew() async {
    final j = await _tokenRequest(app, {'grant_type': 'refresh_token', 'refresh_token': refresh});
    expires = DateTime.now().add(Duration(seconds: (j['expires_in'] as num? ?? 3600).toInt() - 60));
    if (j['refresh_token'] case final String next when next != refresh) {
      refresh = next;
      await onRotate?.call(next).catchError((_) {}); // o antigo ainda vale por um tempo
    }
    return token = j['access_token'] as String;
  }

  return ({String? stale}) async {
    if (!app.available) throw CloudAuthException(currentL10n.networkCloudNoKey(app.name));
    if (token != null && token != stale && DateTime.now().isBefore(expires)) return token!;
    return await (asking ??= renew().whenComplete(() {
      asking = null;
    }));
  };
}

Future<Map<String, dynamic>> _tokenRequest(CloudApp app, Map<String, String> form) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.postUrl(Uri.parse(app.token));
    req.headers.contentType = ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
    req.write(Uri(queryParameters: {...form, 'client_id': app.key}).query);
    final res = await req.close();
    final text = await utf8.decoder.bind(res).join();
    Map<String, dynamic>? j;
    try {
      j = jsonDecode(text) as Map<String, dynamic>;
    } on Object {
      // proxy ou portal de Wi-Fi devolvendo HTML: erro comum, não login inválido
    }
    if (res.statusCode == 200 && j != null) return j;
    // Acesso retirado, credencial vencida ou a conta pede confirmação de novo.
    if (const {'invalid_grant', 'interaction_required'}.contains(j?['error'])) {
      throw CloudAuthException(currentL10n.networkCloudSignInAgain(app.name), revoked: true);
    }
    throw CloudAuthException('${app.name}: ${j?['error'] ?? 'HTTP ${res.statusCode}'}');
  } finally {
    client.close();
  }
}
