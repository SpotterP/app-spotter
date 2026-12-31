// material.dart está marcado como obsoleto en toda la app; se silencia para no sumar avisos
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:app_spotter/config/environment.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/login_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/keycloak_sign_in_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Entrar con Keycloak (issue #213). Ni el navegador, ni Keycloak, ni la API son de verdad.
void main() {
  const label = 'Entrar con Keycloak';
  const cancelled = 'Has cancelado el acceso con Keycloak';

  final session = {
    'token': 'token-marta',
    'refreshToken': 'refresh-marta',
    'user': {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER'},
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  tearDown(() => Environment.keycloakEnabledOverride = null);

  group('el flujo con PKCE', () {
    test('code_challenge del ejemplo del RFC 7636', () {
      expect(codeChallenge('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'), 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
    });

    test('abre Keycloak y cambia el code por el access token', () async {
      late Uri opened;
      late Map<String, String> sent;

      final token = await requestKeycloakToken(
        browser: (url, scheme) async {
          opened = Uri.parse(url);
          expect(scheme, 'spotter');
          return 'spotter://callback?code=abc&state=${opened.queryParameters['state']}';
        },
        client: MockClient((request) async {
          sent = request.bodyFields;
          return http.Response(jsonEncode({'access_token': 'at'}), 200);
        }),
      );

      expect(token, 'at');
      expect(opened.queryParameters['redirect_uri'], 'spotter://callback');
      expect(opened.queryParameters['code_challenge_method'], 'S256');
      expect(sent['code'], 'abc');
      expect(codeChallenge(sent['code_verifier']!), opened.queryParameters['code_challenge']);
    });

    test('cerrar el navegador o cancelar devuelve null', () async {
      expect(await requestKeycloakToken(browser: (url, scheme) async => throw PlatformException(code: 'CANCELED')), isNull);
      expect(
        await requestKeycloakToken(
          browser: (url, scheme) async => 'spotter://callback?error=access_denied&state=${Uri.parse(url).queryParameters['state']}',
        ),
        isNull,
      );
    });

    test('con otro state, o si Keycloak no da el token, falla', () async {
      final noToken = MockClient((request) async => http.Response('{"error":"invalid_grant"}', 400));

      await expectLater(
        requestKeycloakToken(browser: (url, scheme) async => 'spotter://callback?code=abc&state=otro', client: noToken),
        throwsFormatException,
      );
      await expectLater(
        requestKeycloakToken(
          browser: (url, scheme) async => 'spotter://callback?code=abc&state=${Uri.parse(url).queryParameters['state']}',
          client: noToken,
        ),
        throwsFormatException,
      );
    });
  });

  group('en la app', () {
    test('manda el access token a la API y guarda la sesión', () async {
      final calls = <String>[];
      Map<String, dynamic>? sent;
      final auth = AuthProvider(
        keycloakToken: () async => 'at',
        httpRequest: (path, {method = 'GET', body, token}) async {
          calls.add('$method $path');
          sent = body;
          return session;
        },
      );

      expect(await auth.loginWithKeycloak(), isTrue);
      expect(calls, ['POST /auth/keycloak']);
      expect(sent, {'accessToken': 'at'});
      expect(await const FlutterSecureStorage().read(key: 'token'), 'token-marta');
    });

    test('si Marta cancela o algo falla, hay mensaje y no hay sesión', () async {
      final cases = <String, AuthProvider>{
        cancelled: AuthProvider(keycloakToken: () async => null),
        'No se ha podido entrar con Keycloak': AuthProvider(keycloakToken: () async => throw const FormatException('state')),
        'Token no válido': AuthProvider(
          keycloakToken: () async => 'at',
          httpRequest: (path, {method = 'GET', body, token}) async => throw ApiException('Token no válido', 401),
        ),
      };

      for (final entry in cases.entries) {
        expect(await entry.value.loginWithKeycloak(), isFalse);
        expect(entry.value.error, entry.key);
        expect(entry.value.isLoggedIn, isFalse);
        expect(entry.value.loading, isFalse);
      }
    });

    Future<void> open(WidgetTester tester, AuthProvider auth) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: LoginScreen())),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('sin KEYCLOAK_URL no sale el botón', (tester) async {
      Environment.keycloakEnabledOverride = false;

      await open(tester, AuthProvider());

      expect(find.text(label), findsNothing);
    });

    testWidgets('con Keycloak configurado sale el botón y al cancelar se ve el mensaje', (tester) async {
      Environment.keycloakEnabledOverride = true;
      await open(tester, AuthProvider(keycloakToken: () async => null));

      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();

      expect(find.text(cancelled), findsOneWidget);
    });
  });
}
