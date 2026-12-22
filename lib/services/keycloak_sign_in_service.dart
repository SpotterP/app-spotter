import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;

import '../config/environment.dart';

typedef KeycloakTokenProvider = Future<String?> Function();

// Abre el navegador y devuelve la dirección con la que se vuelve a la app. Los tests lo cambian
typedef BrowserLogin = Future<String> Function(String url, String callbackScheme);

const keycloakCallbackScheme = 'spotter';
const keycloakRedirectUri = '$keycloakCallbackScheme://callback';

Future<String> _openBrowser(String url, String callbackScheme) =>
    FlutterWebAuth2.authenticate(url: url, callbackUrlScheme: callbackScheme);

String _base64Url(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

String _randomText() {
  final random = Random.secure();
  return _base64Url(List.generate(32, (_) => random.nextInt(256)));
}

String codeChallenge(String verifier) => _base64Url(sha256.convert(ascii.encode(verifier)).bytes);

Future<String?> requestKeycloakToken({BrowserLogin browser = _openBrowser, http.Client? client}) async {
  final realm = '${Environment.keycloakUrl}/realms/${Environment.keycloakRealm}/protocol/openid-connect';
  final state = _randomText();
  final verifier = _randomText();

  final authUrl = Uri.parse('$realm/auth').replace(queryParameters: {
    'client_id': Environment.keycloakClientId,
    'redirect_uri': keycloakRedirectUri,
    'response_type': 'code',
    'scope': 'openid email profile',
    'state': state,
    'code_challenge': codeChallenge(verifier),
    'code_challenge_method': 'S256',
  });

  final String result;
  try {
    result = await browser(authUrl.toString(), keycloakCallbackScheme);
  } on PlatformException catch (e) {
    if (e.code == 'CANCELED') return null;
    rethrow;
  }

  final params = Uri.parse(result).queryParameters;
  // Sin un state igual al que salió de aquí, la respuesta no es de este acceso
  if (params['state'] != state) throw const FormatException('state');
  if (params['error'] == 'access_denied') return null;
  final code = params['code'];
  if (code == null) throw const FormatException('code');

  final post = client?.post ?? http.post;
  final response = await post(Uri.parse('$realm/token'), body: {
    'grant_type': 'authorization_code',
    'client_id': Environment.keycloakClientId,
    'code': code,
    'redirect_uri': keycloakRedirectUri,
    'code_verifier': verifier,
  }).timeout(const Duration(seconds: 15));

  final token = response.statusCode == 200 ? (jsonDecode(response.body) as Map)['access_token'] : null;
  if (token is! String) throw const FormatException('token');
  return token;
}
