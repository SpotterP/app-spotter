// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/strava_service.dart';
import 'package:app_spotter/widgets/strava_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Conexión con Strava (issue #195). Ni el navegador, ni Strava, ni la API son de verdad:
// la API es una falsa que recuerda si la cuenta está conectada.

const _authorizeUrl =
    'https://www.strava.com/oauth/authorize?client_id=123456&redirect_uri=https%3A%2F%2Fspotter.example&response_type=code&scope=activity%3Awrite%2Cactivity%3Aread&approval_prompt=auto';

// La API de Strava que ve la app: GET, POST (conectar) y DELETE (desconectar) en /users/me/strava
class FakeStravaApi {
  bool connected = false;
  // Si no es null, conectar responde con este error
  Object? connectFailure;

  Future<dynamic> answer(String method, String path, Map<String, dynamic>? body) async {
    if (path != '/users/me/strava') throw StateError('Ruta inesperada: $path');

    if (method == 'GET') {
      if (connected) {
        return {'connected': true, 'configured': true, 'athleteId': '2659941', 'athleteName': 'Marta Robles'};
      }
      return {'connected': false, 'configured': true, 'clientId': '123456', 'authorizeUrl': _authorizeUrl};
    }

    if (method == 'POST') {
      if (connectFailure != null) throw connectFailure!;
      connected = true;
      return {'connected': true, 'athleteId': '2659941', 'athleteName': 'Marta Robles'};
    }

    if (method == 'DELETE') {
      connected = false;
      return {'connected': false};
    }

    throw StateError('Método inesperado: $method');
  }
}

// Un navegador falso que vuelve a Spotter con el código, como haría Strava
Future<String> stravaAccepts(String url, String scheme) async {
  final state = Uri.parse(url).queryParameters['state'];
  return 'spotter://localhost/strava-callback?state=$state&code=codigo-marta';
}

// Un navegador falso en el que la persona cancela el permiso: Strava vuelve con access_denied
Future<String> stravaDenies(String url, String scheme) async {
  final state = Uri.parse(url).queryParameters['state'];
  return 'spotter://localhost/strava-callback?error=access_denied&state=$state';
}

// Un navegador falso que se cierra sin volver a Spotter
Future<String> stravaClosed(String url, String scheme) async {
  throw PlatformException(code: 'CANCELED');
}

Finder stravaSwitch() => find.descendant(of: find.byType(StravaCard), matching: find.byType(Switch));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  // Una sesión con la API falsa de Strava (y todas las llamadas que se hagan, apuntadas)
  late List<String> calls;
  late List<Map<String, dynamic>?> bodies;

  AuthProvider session(FakeStravaApi api) {
    calls = [];
    bodies = [];
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        bodies.add(body);
        return api.answer(method, path, body);
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }

  group('llamadas a la API de Strava', () {
    test('getStatus pide GET /users/me/strava y lee si está conectada, con el atleta', () async {
      final api = FakeStravaApi()..connected = true;
      final auth = session(api);

      final status = await StravaService.getStatus(auth);

      expect(calls, ['GET /users/me/strava']);
      expect(status.connected, isTrue);
      expect(status.athleteName, 'Marta Robles');
    });

    test('getStatus desconectada trae la url de autorización para conectar', () async {
      final status = await StravaService.getStatus(session(FakeStravaApi()));

      expect(status.connected, isFalse);
      expect(status.configured, isTrue);
      expect(status.authorizeUrl, _authorizeUrl);
    });

    test('connect manda el código con POST y devuelve el nombre del atleta', () async {
      final auth = session(FakeStravaApi());

      final name = await StravaService.connect(auth, 'codigo-marta');

      expect(calls, ['POST /users/me/strava']);
      expect(bodies.single, {'code': 'codigo-marta'});
      expect(name, 'Marta Robles');
    });

    test('disconnect pide DELETE /users/me/strava', () async {
      final api = FakeStravaApi()..connected = true;
      final auth = session(api);

      await StravaService.disconnect(auth);

      expect(calls, ['DELETE /users/me/strava']);
      expect(api.connected, isFalse);
    });
  });

  group('la vuelta por Strava', () {
    test('la url de Strava vuelve a la app (spotter://localhost/strava-callback) y lleva un state nuevo', () {
      final url = Uri.parse(StravaService.buildAuthorizeUrl(_authorizeUrl, 'estado-1'));

      expect(url.queryParameters['redirect_uri'], 'spotter://localhost/strava-callback');
      expect(url.queryParameters['state'], 'estado-1');
      // El resto de la url (cliente y permisos) se queda igual
      expect(url.queryParameters['client_id'], '123456');
      expect(url.queryParameters['scope'], 'activity:write,activity:read');
      expect(url.host, 'www.strava.com');
    });

    test('con el permiso dado devuelve el código', () async {
      late Uri opened;
      final code = await StravaService.askForCode(_authorizeUrl, browser: (url, scheme) async {
        opened = Uri.parse(url);
        expect(scheme, 'spotter');
        return stravaAccepts(url, scheme);
      });

      expect(code, 'codigo-marta');
      expect(opened.queryParameters['redirect_uri'], 'spotter://localhost/strava-callback');
    });

    test('cerrar el navegador sin volver devuelve null (cancelado, sin error)', () async {
      expect(await StravaService.askForCode(_authorizeUrl, browser: stravaClosed), isNull);
    });

    test('cancelar el permiso en Strava devuelve null (access_denied)', () async {
      expect(await StravaService.askForCode(_authorizeUrl, browser: stravaDenies), isNull);
    });

    test('si el state no es el que salió de Spotter, falla (no es de esta conexión)', () async {
      await expectLater(
        StravaService.askForCode(_authorizeUrl,
            browser: (url, scheme) async => 'spotter://localhost/strava-callback?code=abc&state=otro'),
        throwsA(isA<FormatException>()),
      );
    });

    test('si Strava vuelve sin código, falla', () async {
      await expectLater(
        StravaService.askForCode(_authorizeUrl, browser: (url, scheme) async {
          final state = Uri.parse(url).queryParameters['state'];
          return 'spotter://localhost/strava-callback?state=$state';
        }),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('la tarjeta de Strava en Perfil', () {
    // Abre la tarjeta con una sesión y la API falsa, y espera a que cargue el estado
    Future<void> openCard(WidgetTester tester, FakeStravaApi api, {Future<String> Function(String, String)? browser}) async {
      final auth = session(api);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ChangeNotifierProvider<AuthProvider>.value(
            value: auth,
            child: ListView(children: [StravaCard(browser: browser ?? stravaAccepts)]),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('conectar: pulsa Conectar, acepta en Strava y ve la cuenta conectada', (tester) async {
      final api = FakeStravaApi();
      await openCard(tester, api);

      expect(tester.widget<Switch>(stravaSwitch()).value, isFalse);

      await tester.tap(stravaSwitch());
      await tester.pumpAndSettle();

      // Manda el código a la API y enseña el estado conectado con el atleta
      expect(calls, contains('POST /users/me/strava'));
      expect(bodies.last, {'code': 'codigo-marta'});
      expect(find.text('Conectado como Marta Robles'), findsOneWidget);
      expect(tester.widget<Switch>(stravaSwitch()).value, isTrue);
      expect(tester.widget<Switch>(stravaSwitch()).value, isTrue);
    });

    testWidgets('cancelar el permiso: vuelve a Spotter y sigue sin conectar, sin error', (tester) async {
      final api = FakeStravaApi();
      await openCard(tester, api, browser: stravaDenies);

      await tester.tap(stravaSwitch());
      await tester.pumpAndSettle();

      expect(calls, isNot(contains('POST /users/me/strava')));
      expect(tester.widget<Switch>(stravaSwitch()).value, isFalse);
      expect(find.textContaining('No se ha podido'), findsNothing);
      expect(find.text('Reintentar'), findsNothing);
    });

    testWidgets('desconectar pide confirmación; cancelar no borra, confirmar desconecta', (tester) async {
      final api = FakeStravaApi()..connected = true;
      await openCard(tester, api);

      expect(find.text('Conectado como Marta Robles'), findsOneWidget);

      // Primero se pulsa y se cancela la confirmación: nada cambia
      await tester.tap(stravaSwitch());
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
      await tester.pumpAndSettle();
      expect(calls, isNot(contains('DELETE /users/me/strava')));
      expect(find.text('Conectado como Marta Robles'), findsOneWidget);

      // Ahora se confirma: se llama a DELETE y vuelve a salir sin conectar
      await tester.tap(stravaSwitch());
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Desconectar')));
      await tester.pumpAndSettle();

      expect(calls, contains('DELETE /users/me/strava'));
      expect(tester.widget<Switch>(stravaSwitch()).value, isFalse);
      expect(find.text('Conectado como Marta Robles'), findsNothing);
    });

    testWidgets('si la conexión falla: enseña el error con Reintentar, y Reintentar vuelve a conectar', (tester) async {
      final api = FakeStravaApi()..connectFailure = ApiException('Strava no responde: inténtalo más tarde', 503);
      await openCard(tester, api);

      await tester.tap(stravaSwitch());
      await tester.pumpAndSettle();

      expect(find.text('Strava no responde: inténtalo más tarde'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(stravaSwitch(), findsNothing);

      // Strava vuelve a responder: Reintentar repite la conexión y ya sale conectada
      api.connectFailure = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Conectado como Marta Robles'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
    });

    testWidgets('la tarjeta sale en Perfil, en la sección CONEXIONES, con el estado de la API', (tester) async {
      tester.view.physicalSize = const Size(390, 3600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final api = FakeStravaApi()..connected = true;
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (path == '/users/me') {
            return {'user': {'_id': 'u1', 'name': 'Marta Robles', 'email': 'marta@example.com', 'role': 'USER'}};
          }
          if (path == '/users/me/strava') return api.answer(method, path, body);
          if (path.startsWith('/users/me/sessions')) {
            return {'sessions': [], 'pagination': {'page': 1, 'limit': 20, 'total': 0}};
          }
          return <String, dynamic>{};
        },
      );
      auth.user = User.fromJson({'_id': 'u1', 'name': 'Marta Robles', 'email': 'marta@example.com', 'role': 'USER'});
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: const MaterialApp(home: ProfileScreen(stravaBrowser: stravaAccepts)),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Conexiones'), findsOneWidget);
      expect(find.text('Conectado como Marta Robles'), findsOneWidget);
      expect(tester.widget<Switch>(stravaSwitch()).value, isTrue);
    });
  });
}
