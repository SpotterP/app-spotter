import 'dart:convert';

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/change_password_screen.dart';
import 'package:app_spotter/screens/profile_edit_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:app_spotter/widgets/access_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Editar el perfil y cambiar la contraseña. La API se sustituye por una falsa que apunta qué le piden.
void main() {
  const storage = FlutterSecureStorage();

  late List<String> called;
  late List<Map<String, dynamic>?> bodies;
  late List<String?> tokens;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 'token-viejo', 'refreshToken': 'refresh-viejo'});
    called = [];
    bodies = [];
    tokens = [];
  });

  // Un AuthProvider con sesión abierta y una API falsa. La respuesta se decide con "answer"
  AuthProvider session(Future<dynamic> Function(String path, String method, Map<String, dynamic>? body) answer) {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        called.add('$method $path');
        bodies.add(body);
        tokens.add(token);
        return answer(path, method, body);
      },
    );
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 'token-viejo';
    auth.refreshToken = 'refresh-viejo';
    return auth;
  }

  group('updateProfile', () {
    test('manda PUT /users/me con el nombre y el email, y guarda lo que devuelve la API', () async {
      final auth = session((path, method, body) async => {
            'user': {'_id': 'u1', 'name': 'Marta Nueva', 'email': 'nueva@example.com', 'role': 'USER'},
          });

      final error = await auth.updateProfile(name: 'Marta Nueva', email: 'nueva@example.com');

      expect(error, isNull);
      expect(called, ['PUT /users/me']);
      expect(bodies.single, {'name': 'Marta Nueva', 'email': 'nueva@example.com'});
      // Va con el token de la sesión
      expect(tokens.single, 'token-viejo');
      expect(auth.user!.name, 'Marta Nueva');
      expect(auth.user!.email, 'nueva@example.com');
      // Y queda guardado en el móvil, para que siga al cerrar la app
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('user')!)['name'], 'Marta Nueva');
    });

    test('si el email ya lo usa otra persona devuelve el motivo y el usuario no cambia', () async {
      final auth = session((path, method, body) async => throw ApiException('email ya existe', 409));

      final error = await auth.updateProfile(name: 'Marta', email: 'otra@example.com');

      expect(error, 'email ya existe');
      expect(auth.user!.email, 'marta@example.com');
    });
  });

  group('changePassword', () {
    test('manda PUT /users/me/password y, si va bien, cierra la sesión del móvil y deja un aviso', () async {
      final auth = session((path, method, body) async => null);

      final result = await auth.changePassword('actual-123', 'nueva-12345');

      expect(result.error, isNull);
      expect(called, ['PUT /users/me/password']);
      expect(bodies.single, {'currentPassword': 'actual-123', 'newPassword': 'nueva-12345'});
      // La sesión se borra aquí: en memoria y en el móvil
      expect(auth.isLoggedIn, isFalse);
      expect(auth.token, isNull);
      expect(await storage.read(key: 'token'), isNull);
      expect(await storage.read(key: 'refreshToken'), isNull);
      // No se llama a /auth/logout: el servidor ya ha cerrado las sesiones y los tokens no valen
      expect(called, isNot(contains('POST /auth/logout')));
      // El login enseñará el aviso
      expect(auth.notice, contains('Contraseña cambiada'));
    });

    test('con la actual incorrecta (400) avisa y la sesión sigue abierta, sin intentar renovar el token', () async {
      final auth = session((path, method, body) async => throw ApiException('La contraseña actual no es correcta', 400));

      final result = await auth.changePassword('equivocada', 'nueva-12345');

      expect(result.wrongCurrent, isTrue);
      expect(result.error, 'La contraseña actual no es correcta');
      expect(auth.isLoggedIn, isTrue);
      expect(await storage.read(key: 'token'), 'token-viejo');
      // Solo una petición: un 400 no es un token caducado, así que no hay renovación ni reintento
      expect(called, ['PUT /users/me/password']);
      expect(auth.notice, isNull);
    });

    test('un fallo de otro tipo (sin conexión) no se toma por contraseña incorrecta', () async {
      final auth = session((path, method, body) async => throw ApiException('No se puede conectar', 0));

      final result = await auth.changePassword('actual-123', 'nueva-12345');

      expect(result.wrongCurrent, isFalse);
      expect(result.error, 'No se puede conectar');
      expect(auth.isLoggedIn, isTrue);
    });

    test('el aviso se quita al volver a intentar entrar', () async {
      final auth = session((path, method, body) async {
        if (path == '/auth/login') throw ApiException('Email o contraseña incorrectos', 401);
        return null;
      });
      await auth.changePassword('actual-123', 'nueva-12345');
      expect(auth.notice, isNotNull);

      await auth.login('marta@example.com', 'mala');

      expect(auth.notice, isNull);
    });
  });

  group('pantalla Editar perfil', () {
    Future<void> open(WidgetTester tester, AuthProvider auth) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileEditScreen())),
                    child: const Text('abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('sale con los datos de ahora y, con un nombre vacío o un email mal escrito, no llama a la API', (tester) async {
      final auth = session((path, method, body) async => null);
      await open(tester, auth);

      expect(find.widgetWithText(TextFormField, 'Marta'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'marta@example.com'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Marta'), '   ');
      await tester.enterText(find.widgetWithText(TextFormField, 'marta@example.com'), 'esto-no-es-un-email');
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Escribe tu nombre'), findsOneWidget);
      expect(find.text('Escribe un email válido'), findsOneWidget);
      expect(called, isEmpty);
    });

    testWidgets('al guardar manda los datos, vuelve atrás y avisa', (tester) async {
      final auth = session((path, method, body) async => {
            'user': {'_id': 'u1', 'name': 'Marta Nueva', 'email': 'marta@example.com', 'role': 'USER'},
          });
      await open(tester, auth);

      await tester.enterText(find.widgetWithText(TextFormField, 'Marta'), 'Marta Nueva');
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(called, ['PUT /users/me']);
      expect(bodies.single, {'name': 'Marta Nueva', 'email': 'marta@example.com'});
      expect(find.text('Perfil guardado'), findsOneWidget);
      expect(find.text('EDITAR PERFIL'), findsNothing);
    });

    testWidgets('sin cambios vuelve atrás sin llamar a la API', (tester) async {
      final auth = session((path, method, body) async => null);
      await open(tester, auth);

      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(called, isEmpty);
      expect(find.text('EDITAR PERFIL'), findsNothing);
    });

    testWidgets('si el email ya existe, enseña el error y se queda en la pantalla', (tester) async {
      final auth = session((path, method, body) async => throw ApiException('email ya existe', 409));
      await open(tester, auth);

      await tester.enterText(find.widgetWithText(TextFormField, 'marta@example.com'), 'otra@example.com');
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('email ya existe'), findsOneWidget);
      expect(find.text('EDITAR PERFIL'), findsOneWidget);
    });
  });

  group('pantalla Cambiar contraseña', () {
    Future<void> open(WidgetTester tester, AuthProvider auth) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChangePasswordScreen())),
                    child: const Text('abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    Finder field(String label) => find.descendant(of: find.widgetWithText(AccessField, label), matching: find.byType(TextFormField));

  Future<void> fill(WidgetTester tester, {String current = 'actual-123', String next = 'nueva-12345', String? repeat}) async {
      await tester.enterText(field('Contraseña actual'), current);
      await tester.enterText(field('Contraseña nueva'), next);
      await tester.enterText(field('Repite la contraseña nueva'), repeat ?? next);
      await tester.ensureVisible(find.widgetWithText(MetalButton, 'Cambiar contraseña'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MetalButton, 'Cambiar contraseña'));
      await tester.pumpAndSettle();
    }

    testWidgets('con una nueva de menos de 8 caracteres o que no coincide no llama a la API', (tester) async {
      final auth = session((path, method, body) async => null);
      await open(tester, auth);

      await fill(tester, next: 'corta', repeat: 'otra');

      expect(find.text('Mínimo 8 caracteres'), findsOneWidget);
      expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
      expect(called, isEmpty);
    });

    testWidgets('con la actual incorrecta el error sale junto a su campo y no se cierra la sesión', (tester) async {
      final auth = session((path, method, body) async => throw ApiException('La contraseña actual no es correcta', 400));
      await open(tester, auth);

      await fill(tester);

      expect(find.text('La contraseña actual no es correcta'), findsOneWidget);
      expect(find.text('CAMBIAR CONTRASEÑA'), findsOneWidget);
      expect(auth.isLoggedIn, isTrue);
    });

    testWidgets('si va bien cierra la sesión y quita la pantalla', (tester) async {
      final auth = session((path, method, body) async => null);
      await open(tester, auth);

      await fill(tester);

      expect(called, ['PUT /users/me/password']);
      expect(auth.isLoggedIn, isFalse);
      expect(auth.notice, contains('Contraseña cambiada'));
      // La pantalla de cambiar contraseña ya no está encima
      expect(find.text('Repite la contraseña nueva'), findsNothing);
    });
  });
}
