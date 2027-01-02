import 'package:flutter/foundation.dart';

// Calcula la URL de la API (backend-spotter, puerto 1337 por defecto) según la plataforma.
class Environment {
  // Se puede cambiar al arrancar: flutter run --dart-define=API_URL=http://192.168.1.10:1337
  // El build de release de GitHub pasa la URL de producción desde la variable del repo API_URL.
  static const String _envApiUrl = String.fromEnvironment('API_URL');

  // Keycloak para "Entrar con Keycloak" (Google, GitHub o usuario del realm). No son secretos:
  // flutter run --dart-define=KEYCLOAK_URL=http://localhost:8080
  static const String _envKeycloakUrl = String.fromEnvironment('KEYCLOAK_URL');
  static const String _envKeycloakRealm = String.fromEnvironment('KEYCLOAK_REALM');
  static const String _envKeycloakClientId = String.fromEnvironment('KEYCLOAK_CLIENT_ID');

  static String get keycloakUrl => normalizeUrl(_envKeycloakUrl);
  static String get keycloakRealm => _envKeycloakRealm.isEmpty ? 'spotter' : _envKeycloakRealm;
  static String get keycloakClientId => _envKeycloakClientId.isEmpty ? 'spotter-app' : _envKeycloakClientId;

  // Spotify para conectar la cuenta de música. No son secretos: el cliente y la vuelta a la app
  // se pasan al compilar (--dart-define=SPOTIFY_CLIENT_ID=... --dart-define=SPOTIFY_REDIRECT_URI=spotter://callback).
  // El secreto del cliente y los tokens viven solo en el servidor
  static const String _envSpotifyClientId = String.fromEnvironment('SPOTIFY_CLIENT_ID');
  static const String _envSpotifyRedirectUri = String.fromEnvironment('SPOTIFY_REDIRECT_URI');

  @visibleForTesting
  static String? spotifyClientIdOverride;
  @visibleForTesting
  static String? spotifyRedirectUriOverride;

  static String get spotifyClientId => spotifyClientIdOverride ?? _envSpotifyClientId;
  static String get spotifyRedirectUri => spotifyRedirectUriOverride ?? _envSpotifyRedirectUri;

  // Matomo, para las estadísticas de uso. Sin MATOMO_URL no se manda nada:
  // flutter run --dart-define=MATOMO_URL=http://10.0.2.2:8080 --dart-define=MATOMO_SITE_ID=1
  static const String _envMatomoUrl = String.fromEnvironment('MATOMO_URL');
  static const String _envMatomoSiteId = String.fromEnvironment('MATOMO_SITE_ID');

  @visibleForTesting
  static String? matomoUrlOverride;

  static String get matomoUrl => normalizeUrl(matomoUrlOverride ?? _envMatomoUrl);
  static String get matomoSiteId => _envMatomoSiteId.isEmpty ? '1' : _envMatomoSiteId;

  @visibleForTesting
  static bool? keycloakEnabledOverride;

  // En web no: la vuelta spotter://callback es del móvil (la web de Spotter es webapp-spotter)
  static bool get keycloakEnabled => keycloakEnabledOverride ?? (!kIsWeb && keycloakUrl.isNotEmpty);

  static String get apiUrl => normalizeUrl(_envApiUrl.isNotEmpty ? _envApiUrl : _defaultUrl);

  // Lo que se usa en desarrollo, cuando nadie pasó API_URL.
  static String get _defaultUrl {
    // En el emulador de Android, localhost es el propio móvil,
    // por eso se usa 10.0.2.2 para llegar al ordenador.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:1337';
    }
    // iOS, web y escritorio
    return 'http://localhost:1337';
  }

  // Quita las barras finales: el cliente arma '<base><path>' y el path ya empieza en barra,
  // así que una base acabada en barra pediría 'https://api.tudominio.com//auth'.
  @visibleForTesting
  static String normalizeUrl(String url) => url.replaceAll(RegExp(r'/+$'), '');
}
