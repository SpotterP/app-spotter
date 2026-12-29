import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

import '../models/strava_status.dart';
import '../providers/auth_provider.dart';

// Abre el navegador con la url de Strava y devuelve la dirección con la que se vuelve a la app.
// Los tests lo cambian por uno falso
typedef StravaBrowser = Future<String> Function(String url, String callbackScheme);

// La app se llama spotter:// (igual que en Keycloak). Strava solo deja un dominio de vuelta por aplicación,
// el de la web, pero localhost está siempre permitido: por eso la vuelta es spotter://localhost/...
const stravaCallbackScheme = 'spotter';
const stravaRedirectUri = 'spotter://localhost/strava-callback';

Future<String> _openBrowser(String url, String callbackScheme) =>
    FlutterWebAuth2.authenticate(url: url, callbackUrlScheme: callbackScheme);

// Un texto al azar para el state: así sabemos que la vuelta es de esta conexión
String _randomState() {
  final random = Random.secure();
  return base64Url.encode(List.generate(24, (_) => random.nextInt(256))).replaceAll('=', '');
}

// Llamadas a la API de la conexión con Strava del propio usuario (/users/me/strava).
// Son rutas protegidas: usan auth.authorizedRequest, que manda el token de la sesión.
// Los tokens de Strava viven solo en el servidor; la app nunca los guarda.
class StravaService {
  // GET /users/me/strava. Si está conectada trae el atleta; si no, la url para autorizar
  static Future<StravaStatus> getStatus(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/strava');

    return StravaStatus.fromJson(data as Map<String, dynamic>);
  }

  // POST /users/me/strava con el código que Strava devolvió. Devuelve el nombre del atleta.
  // 422 si el código no vale; 503 si Strava no responde
  static Future<String> connect(AuthProvider auth, String code) async {
    final data = await auth.authorizedRequest('/users/me/strava', method: 'POST', body: {'code': code});

    return data['athleteName'] as String? ?? 'Atleta de Strava';
  }

  // DELETE /users/me/strava. Borra los tokens del servidor y deja de mandar entrenamientos a Strava
  static Future<void> disconnect(AuthProvider auth) async {
    await auth.authorizedRequest('/users/me/strava', method: 'DELETE');
  }

  // La url de autorización que da la API, pero con la vuelta a la app y con el state de esta conexión.
  // El resto (cliente y permisos) se queda como lo manda el servidor
  static String buildAuthorizeUrl(String authorizeUrl, String state) {
    final uri = Uri.parse(authorizeUrl);

    return uri.replace(queryParameters: {
      ...uri.queryParameters,
      'redirect_uri': stravaRedirectUri,
      'state': state,
    }).toString();
  }

  // Abre Strava para que la persona dé permiso y devuelve el código para el servidor.
  // Devuelve null si no conecta: cerró el navegador o canceló el permiso (no es un error).
  // Lanza FormatException si la vuelta no es de esta conexión (state distinto) o no trae código.
  static Future<String?> askForCode(String authorizeUrl, {StravaBrowser? browser}) async {
    final state = _randomState();

    final String result;
    try {
      result = await (browser ?? _openBrowser)(buildAuthorizeUrl(authorizeUrl, state), stravaCallbackScheme);
    } on PlatformException catch (e) {
      // El usuario ha cerrado el navegador sin terminar
      if (e.code == 'CANCELED') return null;
      rethrow;
    }

    final params = Uri.parse(result).queryParameters;

    // Ha dicho que no en la pantalla de Strava: volvemos sin conectar y sin error
    if (params['error'] == 'access_denied') return null;

    // Sin el mismo state que salió de aquí, la vuelta no es de esta conexión
    if (params['state'] != state) throw const FormatException('state');

    final code = params['code'];
    if (code == null || code.isEmpty) throw const FormatException('code');

    return code;
  }
}
