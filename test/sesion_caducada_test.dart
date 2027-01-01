// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/login_screen.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/auth_service.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/access_field.dart';
import 'package:app_spotter/widgets/back_to_root_on_logout.dart';
import 'package:app_spotter/widgets/state_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// app-spotter#347 (S1): con un token guardado que el backend rechaza (401) y sin refresh
// token con el que renovarlo, la sesión ha caducado de verdad. La app tiene que volver a la
// pantalla de entrar: ninguna pestaña puede quedarse colgada con «No se ha podido cargar ·
// Token no válido» y un Reintentar que no arregla nada.
// La petición se sustituye por una falsa para no salir a la red.
void main() {
  const storage = FlutterSecureStorage();

  // Una sesión abierta con token pero SIN refresh token: el caso que se reproduce en la tarjeta
  Future<AuthProvider> sesionSinRefresh(ApiRequest httpRequest) async {
    SharedPreferences.setMockInitialValues({
      'user': jsonEncode({'_id': 'u1', 'name': 'Ana', 'email': 'ana@example.com', 'role': 'USER'}),
    });
    FlutterSecureStorage.setMockInitialValues({'token': 'token-viejo'});

    final auth = AuthProvider(httpRequest: httpRequest);
    auth.user = User.fromJson({'_id': 'u1', 'name': 'Ana', 'email': 'ana@example.com', 'role': 'USER'});
    auth.token = 'token-viejo';
    return auth;
  }

  test('un 401 sin refresh token cierra la sesión y avisa como cuando falla la renovación', () async {
    final called = <String>[];
    final auth = await sesionSinRefresh((path, {method = 'GET', body, token}) async {
      called.add('$method $path');
      // El backend rechaza el token guardado y no hay nada que canjear
      throw ApiException('Token no válido', 401);
    });

    await expectLater(
      auth.authorizedRequest('/users/me/workouts'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 401)
            .having((e) => e.message, 'message', 'La sesión ha caducado, inicia sesión otra vez'),
      ),
    );

    // Ni se intenta renovar (no hay con qué): se va directo al cierre
    expect(called, ['GET /users/me/workouts']);

    // La sesión queda cerrada y borrada del móvil: la app vuelve al login
    expect(auth.user, isNull);
    expect(auth.token, isNull);
    expect(auth.refreshToken, isNull);
    expect(await storage.read(key: 'token'), isNull);
    expect(await storage.read(key: 'refreshToken'), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user'), isNull);
  });

  test('un refresh token vacío tampoco deja la sesión colgada', () async {
    final auth = await sesionSinRefresh((path, {method = 'GET', body, token}) async {
      throw ApiException('Token no válido', 401);
    });
    auth.refreshToken = '';

    await expectLater(auth.authorizedRequest('/users/me/workouts'), throwsA(isA<ApiException>()));

    expect(auth.user, isNull);
    expect(auth.token, isNull);
    expect(await storage.read(key: 'token'), isNull);
  });

  Map<String, dynamic> sesionNueva(String token) =>
      {'token': token, 'user': {'_id': 'u2', 'name': 'Bea', 'email': 'bea@example.com', 'role': 'USER'}};

  test('el 401 tardío de una sesión anterior no cierra ni usa la nueva', () async {
    final tardia = Completer<dynamic>();
    final called = <String>[];
    final auth = await sesionSinRefresh((path, {method = 'GET', body, token}) async {
      called.add('$path:$token');
      if (path == '/auth/login') return sesionNueva('token-nuevo');
      if (path == '/users/me/workouts') return tardia.future;
      return null;
    });

    final vieja = auth.authorizedRequest('/users/me/workouts');
    await auth.logout();
    await auth.login('bea@example.com', 'x');
    final fallo = expectLater(vieja, throwsA(isA<ApiException>()));
    tardia.completeError(ApiException('Token no válido', 401));
    await fallo;

    expect(auth.user?.id, 'u2');
    expect(auth.token, 'token-nuevo');
    expect(await storage.read(key: 'token'), 'token-nuevo');
    expect(called.where((c) => c.startsWith('/users/me/workouts')).length, 1);
  });

  for (final estado in [0, 429, 503]) {
    test('si /auth/refresh falla con $estado la sesión sigue abierta', () async {
      final auth = await sesionSinRefresh((path, {method = 'GET', body, token}) async {
        throw ApiException('fallo', path == '/auth/refresh' ? estado : 401);
      });
      auth.refreshToken = 'refresh';

      await expectLater(
        auth.authorizedRequest('/users/me/workouts'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', estado)),
      );

      expect(auth.user, isNotNull);
      expect(auth.refreshToken, 'refresh');
    });
  }

  testWidgets('al cerrarse la sesión se quitan las pantallas abiertas encima', (tester) async {
    var loggedIn = true;
    late StateSetter cambiar;
    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(builder: (context, setState) {
        cambiar = setState;
        return BackToRootOnLogout(loggedIn: loggedIn, child: const Text('raíz'));
      }),
    ));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute(builder: (_) => const Text('encima')));
    await tester.pumpAndSettle();

    cambiar(() => loggedIn = false);
    await tester.pumpAndSettle();

    expect(find.text('encima'), findsNothing);
    expect(find.text('raíz'), findsOneWidget);
  });

  testWidgets('la pestaña con el error da paso a la pantalla de entrar', (tester) async {
    final auth = await sesionSinRefresh((path, {method = 'GET', body, token}) async {
      throw ApiException('Token no válido', 401);
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        // Igual que el AuthGate de la app: con sesión, la pestaña; sin ella, el login
        child: MaterialApp(
          home: Consumer<AuthProvider>(
            builder: (_, a, __) => a.isLoggedIn ? const _Pestana() : const LoginScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Ninguna tarjeta de error en pantalla: ni el título genérico ni el mensaje crudo del backend
    expect(find.text('No se ha podido cargar'), findsNothing);
    expect(find.text('Token no válido'), findsNothing);
    expect(find.text('Reintentar'), findsNothing);

    // Y la app vuelve a la pantalla de entrar, con email y contraseña para rellenar
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.widgetWithText(AccessField, 'Email'), findsOneWidget);
    expect(find.widgetWithText(AccessField, 'Contraseña'), findsOneWidget);
  });

  testWidgets('si la sesión caduca mientras Entrenar carga, no queda ningún error suelto', (tester) async {
    final respuesta = Completer<dynamic>();
    final auth = await sesionSinRefresh((path, {method = 'GET', body, token}) => respuesta.future);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: const MaterialApp(home: Scaffold(body: TrainingScreen())),
    ));
    // La pantalla se cierra antes de que el servidor conteste
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    respuesta.completeError(ApiException('Token no válido', 401));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}

// Una pestaña cualquiera de la app: pide sus datos al entrar y, si fallan, enseña la tarjeta
// de error con Reintentar (como hacen Inicio, Plan y las demás)
class _Pestana extends StatefulWidget {
  const _Pestana();

  @override
  State<_Pestana> createState() => _PestanaState();
}

class _PestanaState extends State<_Pestana> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      await context.read<AuthProvider>().authorizedRequest('/users/me/workouts');
      if (mounted) setState(() => _error = null);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(body: StateView.error(message: _error, onRetry: _cargar));
    }
    return const Scaffold(body: Center(child: Text('datos')));
  }

}