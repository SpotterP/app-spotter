import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/login_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/utils/reset_token.dart';
import 'package:app_spotter/widgets/access_field.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Recuperar la contraseña: pedir el correo y elegir la contraseña nueva con el código.
// La API se sustituye por una falsa que apunta qué le piden.
void main() {
  final token = 'a1b2c3d4' * 8;

  late List<String> called;
  late List<Map<String, dynamic>?> bodies;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    called = [];
    bodies = [];
  });

  AuthProvider provider(Future<dynamic> Function(String path, Map<String, dynamic>? body) answer) {
    return AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        called.add('$method $path');
        bodies.add(body);
        return answer(path, body);
      },
    );
  }

  group('extractResetToken', () {
    test('un código suelto se queda igual, sin espacios ni saltos de línea', () {
      expect(extractResetToken(token), token);
      expect(extractResetToken('  $token \n'), token);
      expect(extractResetToken('${token.substring(0, 10)}\n${token.substring(10)}'), token);
    });

    test('de un enlace del correo saca el código', () {
      expect(extractResetToken('https://spotter.example/restablecer?token=$token'), token);
      expect(extractResetToken('  http://localhost:5173/restablecer?token=$token\n'), token);
    });
  });

  group('AuthProvider', () {
    test('forgotPassword manda POST /auth/forgot-password con el email y devuelve null si va bien', () async {
      final auth = provider((path, body) async => null);

      final error = await auth.forgotPassword('marta@example.com');

      expect(error, isNull);
      expect(called, ['POST /auth/forgot-password']);
      expect(bodies.single, {'email': 'marta@example.com'});
    });

    test('forgotPassword devuelve el motivo si falla (por ejemplo, demasiados intentos)', () async {
      final auth = provider((path, body) async => throw ApiException('Demasiados intentos. Espera unos minutos y vuelve a probar', 429));

      final error = await auth.forgotPassword('marta@example.com');

      expect(error, contains('Demasiados intentos'));
    });

    test('resetPassword manda POST /auth/reset-password y, si va bien, deja el aviso para el login', () async {
      final auth = provider((path, body) async => null);

      final result = await auth.resetPassword(token, 'seminari8-nueva');

      expect(result.error, isNull);
      expect(called, ['POST /auth/reset-password']);
      expect(bodies.single, {'token': token, 'newPassword': 'seminari8-nueva'});
      expect(auth.notice, contains('Contraseña cambiada'));
    });

    test('con un código que no vale (400) lo marca como tal y no deja aviso', () async {
      final auth = provider((path, body) async => throw ApiException('El enlace no es válido o ha caducado', 400));

      final result = await auth.resetPassword(token, 'seminari8-nueva');

      expect(result.invalidToken, isTrue);
      expect(result.error, isNotNull);
      expect(auth.notice, isNull);
    });

    test('un fallo de otro tipo (sin conexión) no se toma por código inválido', () async {
      final auth = provider((path, body) async => throw ApiException('No se puede conectar', 0));

      final result = await auth.resetPassword(token, 'seminari8-nueva');

      expect(result.invalidToken, isFalse);
      expect(result.error, 'No se puede conectar');
    });
  });

  // Un login de verdad, con las pantallas encima: el login es la pantalla de inicio
  // La etiqueta va encima del cuadro (AccessField): se busca el campo que va debajo de ella
  Finder field(String label) => find.descendant(of: find.widgetWithText(AccessField, label), matching: find.byType(TextFormField));

  Future<void> openLogin(WidgetTester tester, AuthProvider auth) async {
    // Una pantalla alta: el formulario de la contraseña nueva es largo y en el móvil se desplaza
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: LoginScreen())),
    );
    await tester.pumpAndSettle();
  }

  group('pantallas', () {
    testWidgets('el login tiene el enlace y lleva a Recuperar contraseña', (tester) async {
      final auth = provider((path, body) async => null);
      await openLogin(tester, auth);

      await tester.tap(find.text('He olvidado mi contraseña'));
      await tester.pumpAndSettle();

      expect(find.text('RECUPERAR CONTRASEÑA'), findsOneWidget);
    });

    testWidgets('con un email mal escrito no llama a la API', (tester) async {
      final auth = provider((path, body) async => null);
      await openLogin(tester, auth);
      await tester.tap(find.text('He olvidado mi contraseña'));
      await tester.pumpAndSettle();

      await tester.enterText(field('Email'), 'esto-no-es-un-email');
      await tester.tap(find.text('Enviar correo'));
      await tester.pumpAndSettle();

      expect(find.text('Escribe un email válido'), findsOneWidget);
      expect(called, isEmpty);
    });

    testWidgets('al pedir el correo dice lo mismo exista la cuenta o no, y deja pasar a pegar el código', (tester) async {
      final auth = provider((path, body) async => null);
      await openLogin(tester, auth);
      await tester.tap(find.text('He olvidado mi contraseña'));
      await tester.pumpAndSettle();

      await tester.enterText(field('Email'), 'nadie@example.com');
      await tester.tap(find.text('Enviar correo'));
      await tester.pumpAndSettle();

      expect(called, ['POST /auth/forgot-password']);
      expect(find.textContaining('Si hay una cuenta con ese email'), findsOneWidget);

      await tester.tap(find.text('Ya tengo el código'));
      await tester.pumpAndSettle();
      expect(find.text('CONTRASEÑA NUEVA'), findsOneWidget);
      expect(find.text('Código del correo'), findsOneWidget);
    });

    Future<void> openReset(WidgetTester tester, AuthProvider auth) async {
      await openLogin(tester, auth);
      await tester.tap(find.text('He olvidado mi contraseña'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya tengo el código'));
      await tester.pumpAndSettle();
    }

    Future<void> fill(WidgetTester tester, {String code = '', String next = 'seminari8-nueva', String? repeat}) async {
      await tester.enterText(field('Código del correo'), code.isEmpty ? token : code);
      await tester.enterText(field('Contraseña nueva'), next);
      await tester.enterText(field('Repite la contraseña nueva'), repeat ?? next);
      await tester.tap(find.widgetWithText(MetalButton, 'Cambiar contraseña'));
      await tester.pumpAndSettle();
    }

    testWidgets('sin código, con una contraseña corta o que no coincide no llama a la API', (tester) async {
      final auth = provider((path, body) async => null);
      await openReset(tester, auth);

      await tester.enterText(field('Contraseña nueva'), 'corta');
      await tester.enterText(field('Repite la contraseña nueva'), 'otra');
      await tester.tap(find.widgetWithText(MetalButton, 'Cambiar contraseña'));
      await tester.pumpAndSettle();

      expect(find.text('Pega el código del correo'), findsOneWidget);
      expect(find.text('Mínimo 8 caracteres'), findsOneWidget);
      expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
      expect(called, isEmpty);
    });

    testWidgets('con un código que no vale el error sale junto a su campo y se queda en la pantalla', (tester) async {
      final auth = provider((path, body) async => throw ApiException('El enlace no es válido o ha caducado', 400));
      await openReset(tester, auth);

      await fill(tester);

      expect(find.text('El código no es válido o ha caducado'), findsOneWidget);
      expect(find.text('Código del correo'), findsOneWidget);
    });

    testWidgets('si se pega el enlace entero, manda solo el código', (tester) async {
      final auth = provider((path, body) async => null);
      await openReset(tester, auth);

      await fill(tester, code: 'https://spotter.example/restablecer?token=$token');

      expect(bodies.single, {'token': token, 'newPassword': 'seminari8-nueva'});
    });

    testWidgets('si va bien vuelve al login y enseña el aviso', (tester) async {
      final auth = provider((path, body) async => null);
      await openReset(tester, auth);

      await fill(tester);

      expect(called, ['POST /auth/reset-password']);
      // Las pantallas de recuperar ya no están y se ve el login con su aviso
      expect(find.text('Código del correo'), findsNothing);
      expect(find.widgetWithText(MetalButton, 'Entrar'), findsOneWidget);
      expect(find.text('Contraseña cambiada. Inicia sesión con la nueva.'), findsOneWidget);
    });
  });
}
