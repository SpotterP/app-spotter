import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

import '../config/environment.dart';

// Abre el navegador con la url de Spotify y devuelve la dirección con la que se vuelve a la app.
// Los tests lo cambian por uno falso
typedef SpotifyBrowser = Future<String> Function(String url, String callbackScheme);

// La app se llama spotter:// (igual que en Keycloak y Strava)
const spotifyCallbackScheme = 'spotter';
const spotifyAuthorizeEndpoint = 'https://accounts.spotify.com/authorize';

// Los permisos que pide la app: ver las canciones que suenan y leer las playlists del usuario
const spotifyScopes = 'user-read-recently-played playlist-read-private';

Future<String> _openBrowser(String url, String callbackScheme) =>
    FlutterWebAuth2.authenticate(url: url, callbackUrlScheme: callbackScheme);

// Un texto al azar para el state: así sabemos que la vuelta es de esta conexión
String _randomState() {
  final random = Random.secure();
  return base64Url.encode(List.generate(24, (_) => random.nextInt(256))).replaceAll('=', '');
}

// Conectar la cuenta de música con Spotify. Solo abre el navegador y devuelve el código:
// el canje del código y los tokens se quedan en el servidor, la app nunca los ve.
class SpotifySignInService {
  // El cliente y la vuelta a la app se pasan al compilar (--dart-define).
  // Si falta alguno, el Perfil explica que falta configurar Spotify
  static String get clientId => Environment.spotifyClientId;
  static String get redirectUri => Environment.spotifyRedirectUri;
  static bool get configured => clientId.isNotEmpty && redirectUri.isNotEmpty;

  // La url de autorización de Spotify con el cliente, la vuelta a la app y el state de esta conexión
  static String buildAuthorizeUrl({required String clientId, required String redirectUri, required String state}) {
    return Uri.parse(spotifyAuthorizeEndpoint).replace(queryParameters: {
      'client_id': clientId,
      'response_type': 'code',
      'redirect_uri': redirectUri,
      'scope': spotifyScopes,
      'state': state,
    }).toString();
  }

  // Abre Spotify para que la persona dé permiso y devuelve el código para el servidor.
  // Devuelve null si no conecta (cerró el navegador, canceló el permiso o falta configurar Spotify).
  // Lanza FormatException si la vuelta no es de esta conexión (state distinto) o no trae código.
  static Future<String?> askForCode({SpotifyBrowser? browser}) async {
    if (!configured) return null;

    final state = _randomState();
    final url = buildAuthorizeUrl(clientId: clientId, redirectUri: redirectUri, state: state);

    final String result;
    try {
      result = await (browser ?? _openBrowser)(url, spotifyCallbackScheme);
    } on PlatformException catch (e) {
      // El usuario ha cerrado el navegador sin terminar
      if (e.code == 'CANCELED') return null;
      rethrow;
    }

    final params = Uri.parse(result).queryParameters;

    // Ha dicho que no en la pantalla de Spotify: volvemos sin conectar y sin error
    if (params['error'] == 'access_denied') return null;

    // Sin el mismo state que salió de aquí, la vuelta no es de esta conexión
    if (params['state'] != state) throw const FormatException('state');

    final code = params['code'];
    if (code == null || code.isEmpty) throw const FormatException('code');

    return code;
  }
}
