import 'package:flutter/foundation.dart';

// Calcula la URL de la API (backend-spotter, puerto 1337 por defecto) según la plataforma.
class Environment {
  // Se puede cambiar al arrancar: flutter run --dart-define=API_URL=http://192.168.1.10:1337
  // El build de release de GitHub pasa la URL de producción desde la variable del repo API_URL.
  static const String _envApiUrl = String.fromEnvironment('API_URL');

  // Client ID de Google (el de tipo "Aplicación web", el mismo que GOOGLE_CLIENT_ID de la API y
  // VITE_GOOGLE_CLIENT_ID de la web). No es un secreto. Se pasa al arrancar:
  // flutter run --dart-define=GOOGLE_CLIENT_ID=xxxx.apps.googleusercontent.com
  // Si no se pasa, la app no enseña el botón "Entrar con Google".
  static const String googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

  // Solo para los tests: fuerza que el botón de Google se vea (true) o no (false) sin pasar --dart-define
  @visibleForTesting
  static bool? googleEnabledOverride;

  static bool get googleEnabled => googleEnabledOverride ?? googleClientId.isNotEmpty;

  // Keycloak para "Entrar con Keycloak" (Google, GitHub o usuario del realm). No son secretos:
  // flutter run --dart-define=KEYCLOAK_URL=http://localhost:8080
  static const String _envKeycloakUrl = String.fromEnvironment('KEYCLOAK_URL');
  static const String _envKeycloakRealm = String.fromEnvironment('KEYCLOAK_REALM');
  static const String _envKeycloakClientId = String.fromEnvironment('KEYCLOAK_CLIENT_ID');

  static String get keycloakUrl => normalizeUrl(_envKeycloakUrl);
  static String get keycloakRealm => _envKeycloakRealm.isEmpty ? 'spotter' : _envKeycloakRealm;
  static String get keycloakClientId => _envKeycloakClientId.isEmpty ? 'spotter-app' : _envKeycloakClientId;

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
