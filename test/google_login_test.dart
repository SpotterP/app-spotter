import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Entrar con Google (issue #76). Ni Google ni la API son de verdad: el ID token lo da una función
// falsa (null = Marta cerró la ventana) y la petición a la API también.
void main() {
  const storage = FlutterSecureStorage();

  Map<String, dynamic> session(String role) => {
        'token': 'token-google',
        'refreshToken': 'refresh-google',
        'user': {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': role},
      };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('Marta entra con Google: manda el ID token a la API y guarda la sesión', () async {
    final calls = <String>[];
    Map<String, dynamic>? sentBody;

    final auth = AuthProvider(
      googleIdToken: () async => 'id-token-de-google',
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        sentBody = body;
        return session('USER');
      },
    );

    final entro = await auth.loginWithGoogle();

    expect(entro, isTrue);
    expect(calls, ['POST /auth/google']);
    expect(sentBody, {'idToken': 'id-token-de-google'});
    // Misma sesión que con la contraseña: en memoria y guardada en el móvil
    expect(auth.isLoggedIn, isTrue);
    expect(auth.user!.name, 'Marta');
    expect(auth.token, 'token-google');
    expect(auth.refreshToken, 'refresh-google');
    expect(await storage.read(key: 'token'), 'token-google');
    expect(await storage.read(key: 'refreshToken'), 'refresh-google');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user'), contains('marta@example.com'));
    expect(auth.error, isNull);
    expect(auth.loading, isFalse);
  });

  test('Marta cierra la ventana de Google: vuelve al login sin error y sin llamar a la API', () async {
    var apiCalls = 0;

    final auth = AuthProvider(
      googleIdToken: () async => null,
      httpRequest: (path, {method = 'GET', body, token}) async {
        apiCalls++;
        return null;
      },
    );

    final entro = await auth.loginWithGoogle();

    expect(entro, isFalse);
    expect(apiCalls, 0);
    expect(auth.isLoggedIn, isFalse);
    expect(auth.error, isNull);
    expect(auth.loading, isFalse);
    expect(await storage.read(key: 'token'), isNull);
  });

  test('falla el servidor: sale su mensaje y Marta puede volver a intentarlo', () async {
    var attempt = 0;

    final auth = AuthProvider(
      googleIdToken: () async => 'id-token-de-google',
      httpRequest: (path, {method = 'GET', body, token}) async {
        attempt++;
        if (attempt == 1) throw ApiException('Token de Google no válido', 401);
        return session('USER');
      },
    );

    expect(await auth.loginWithGoogle(), isFalse);
    expect(auth.error, 'Token de Google no válido');
    expect(auth.isLoggedIn, isFalse);
    expect(auth.loading, isFalse);
    expect(await storage.read(key: 'token'), isNull);

    // Segundo intento: el error de antes desaparece y entra
    expect(await auth.loginWithGoogle(), isTrue);
    expect(auth.error, isNull);
    expect(auth.isLoggedIn, isTrue);
  });

  test('un 500 o la falta de conexión dejan su mensaje y loading en false', () async {
    for (final e in [ApiException('Error del servidor', 500), ApiException('No se puede conectar', 0)]) {
      final auth = AuthProvider(
        googleIdToken: () async => 'id-token-de-google',
        httpRequest: (path, {method = 'GET', body, token}) async => throw e,
      );

      expect(await auth.loginWithGoogle(), isFalse);
      expect(auth.error, e.message);
      expect(auth.loading, isFalse);
      expect(auth.isLoggedIn, isFalse);
    }
  });

  test('cerrar la ventana borra el error y el aviso anteriores', () async {
    final auth = AuthProvider(
      googleIdToken: () async => null,
      httpRequest: (path, {method = 'GET', body, token}) async => null,
    );
    auth.error = 'viejo';
    auth.notice = 'aviso viejo';

    expect(await auth.loginWithGoogle(), isFalse);
    expect(auth.error, isNull);
    expect(auth.notice, isNull);
    expect(auth.loading, isFalse);
  });

  test('si Google falla por su cuenta, sale un mensaje genérico y no se llama a la API', () async {
    var apiCalls = 0;

    final auth = AuthProvider(
      googleIdToken: () async => throw Exception('plugin roto'),
      httpRequest: (path, {method = 'GET', body, token}) async {
        apiCalls++;
        return null;
      },
    );

    expect(await auth.loginWithGoogle(), isFalse);
    expect(auth.error, 'No se ha podido entrar con Google');
    expect(apiCalls, 0);
    expect(auth.loading, isFalse);
  });

  test('una cuenta de administrador no entra en la app por Google, igual que con contraseña', () async {
    final auth = AuthProvider(
      googleIdToken: () async => 'id-token-de-google',
      httpRequest: (path, {method = 'GET', body, token}) async => session('ADMIN'),
    );

    expect(await auth.loginWithGoogle(), isFalse);
    expect(auth.isLoggedIn, isFalse);
    expect(auth.error, contains('administrador'));
    expect(await storage.read(key: 'token'), isNull);
  });
}
