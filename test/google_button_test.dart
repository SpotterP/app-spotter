// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/config/environment.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/login_screen.dart';
import 'package:app_spotter/screens/register_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El botón «Entrar con Google» del login y del registro (issue #76). Google y la API son falsos:
// el ID token lo da una función (null = Marta cerró la ventana) y la API contesta lo que toque.
void main() {
  const label = 'Entrar con Google';

  final session = {
    'token': 'token-marta',
    'refreshToken': 'refresh-marta',
    'user': {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER'},
  };

  AuthProvider fakeAuth({Future<String?> Function()? google, Future<dynamic> Function()? api}) {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    return AuthProvider(
      googleIdToken: google ?? () async => 'id-token',
      httpRequest: (path, {method = 'GET', body, token}) async => api == null ? session : api(),
    );
  }

  Future<void> open(WidgetTester tester, AuthProvider auth, Widget screen) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(home: screen)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapGoogle(WidgetTester tester) async {
    final button = find.widgetWithText(OutlinedButton, label);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  tearDown(() => Environment.googleEnabledOverride = null);

  group('sin client ID de Google', () {
    testWidgets('ni el login ni el registro enseñan el botón', (tester) async {
      Environment.googleEnabledOverride = false;

      await open(tester, fakeAuth(), const LoginScreen());
      expect(find.text(label), findsNothing);

      await open(tester, fakeAuth(), const RegisterScreen());
      expect(find.text(label), findsNothing);
    });
  });

  group('con client ID de Google', () {
    setUp(() => Environment.googleEnabledOverride = true);

    testWidgets('Marta entra con Google desde el login y su sesión queda guardada', (tester) async {
      final auth = fakeAuth();
      await open(tester, auth, const LoginScreen());

      await tapGoogle(tester);

      expect(auth.isLoggedIn, isTrue);
      expect(auth.user!.name, 'Marta');
    });

    testWidgets('Marta cierra la ventana: sigue en el login, sin error y sin sesión', (tester) async {
      final auth = fakeAuth(google: () async => null);
      await open(tester, auth, const LoginScreen());

      await tapGoogle(tester);

      expect(auth.isLoggedIn, isFalse);
      expect(auth.error, isNull);
      expect(find.text(label), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Entrar'), findsOneWidget);
    });

    testWidgets('falla el servidor: sale el mensaje y Marta puede volver a intentarlo', (tester) async {
      var attempt = 0;
      final auth = fakeAuth(api: () async {
        attempt++;
        if (attempt == 1) throw ApiException('Token de Google no válido', 401);
        return session;
      });
      await open(tester, auth, const LoginScreen());

      await tapGoogle(tester);
      expect(find.text('Token de Google no válido'), findsOneWidget);
      expect(auth.isLoggedIn, isFalse);

      // El botón sigue ahí y el segundo intento entra
      await tapGoogle(tester);
      expect(auth.isLoggedIn, isTrue);
      expect(find.text('Token de Google no válido'), findsNothing);
    });

    testWidgets('en el registro también está, y al entrar se cierra la pantalla para dejar ver la app', (tester) async {
      final auth = fakeAuth();
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen())),
                  child: const Text('abrir registro'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir registro'));
      await tester.pumpAndSettle();
      expect(find.text('Crear cuenta'), findsWidgets);

      await tapGoogle(tester);

      expect(auth.isLoggedIn, isTrue);
      // La pantalla de registro ya no está encima
      expect(find.byType(RegisterScreen), findsNothing);
    });

    testWidgets('mientras espera a Google el botón se desactiva', (tester) async {
      final auth = fakeAuth(google: () async {
        await Future<void>.delayed(const Duration(seconds: 1));
        return null;
      });
      await open(tester, auth, const LoginScreen());

      final button = find.widgetWithText(OutlinedButton, label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();

      expect(tester.widget<OutlinedButton>(find.byType(OutlinedButton).last).onPressed, isNull);
      await tester.pumpAndSettle(const Duration(seconds: 2));
    });
  });
}
