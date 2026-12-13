import 'package:google_sign_in/google_sign_in.dart';

import '../config/environment.dart';

// Cómo se consigue el ID token de Google. Por defecto abre la ventana de Google del móvil
// (requestGoogleIdToken); los tests pasan una función falsa.
// Devuelve null si el usuario cierra la ventana sin elegir cuenta.
typedef GoogleIdTokenProvider = Future<String?> Function();

// Un solo initialize() por ejecución: google_sign_in no deja llamarlo dos veces
Future<void>? _initialized;

// Abre la ventana de Google y devuelve el ID token de la cuenta elegida, que es lo que
// el backend comprueba en POST /auth/google. Se pide con serverClientId (el client ID "web")
// para que el token salga hecho para el backend, que es quien lo verifica.
Future<String?> requestGoogleIdToken() async {
  final google = GoogleSignIn.instance;
  _initialized ??= google.initialize(serverClientId: Environment.googleClientId);
  try {
    await _initialized;
  } catch (_) {
    // Si el arranque falla, se olvida para que el siguiente intento lo vuelva a probar
    _initialized = null;
    rethrow;
  }

  try {
    final account = await google.authenticate();
    return account.authentication.idToken;
  } on GoogleSignInException catch (e) {
    // Cerrar la ventana no es un error: se vuelve al login sin avisar de nada
    if (e.code == GoogleSignInExceptionCode.canceled) return null;
    rethrow;
  }
}
