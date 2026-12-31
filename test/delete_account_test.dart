// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Borrar la cuenta desde el perfil: la contraseña, la doble confirmación y los errores (tarjeta #65)
void main() {
  late List<String> calls;
  late List<Map<String, dynamic>?> bodies;
  // Lo que responde la API al DELETE: null = va bien (204); si no, el error
  late ApiException? deleteFails;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues(
        {'token': 't', 'refreshToken': 'r'});
    calls = [];
    bodies = [];
    deleteFails = null;
  });

  final userJson = {
    '_id': 'u1',
    'name': 'Marta Pérez',
    'email': 'marta@example.com',
    'role': 'USER'
  };

  AuthProvider session() {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        if (method == 'DELETE') {
          bodies.add(body);
          if (deleteFails != null) throw deleteFails!;
          return null;
        }
        return {'user': userJson};
      },
    );
    auth.user = User.fromJson(userJson);
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }

  group('en el provider', () {
    test(
        'con su contraseña manda DELETE /users/me con ella, borra la sesión y deja un aviso',
        () async {
      final auth = session();

      final result = await auth.deleteAccount('seminari7');

      expect(result.error, isNull);
      expect(calls, ['DELETE /users/me']);
      expect(bodies.single, {'password': 'seminari7'});
      expect(auth.user, isNull);
      expect(auth.token, isNull);
      expect(auth.notice, 'Tu cuenta se ha borrado.');
      expect(await const FlutterSecureStorage().read(key: 'token'), isNull);
    });

    test(
        'contraseña equivocada (400): el error es de la contraseña y la sesión sigue igual',
        () async {
      deleteFails = ApiException('La contraseña no es correcta', 400);
      final auth = session();

      final result = await auth.deleteAccount('mala');

      expect(result.wrongPassword, isTrue);
      expect(result.error, 'La contraseña no es correcta');
      expect(auth.user, isNotNull);
      expect(auth.token, 't');
    });

    test(
        'otro error (409, el único administrador): se avisa, no es de la contraseña y la sesión sigue',
        () async {
      deleteFails = ApiException(
          'No puedes borrar la única cuenta de administrador', 409);
      final auth = session();

      final result = await auth.deleteAccount('seminari7');

      expect(result.wrongPassword, isFalse);
      expect(result.error, 'No puedes borrar la única cuenta de administrador');
      expect(auth.user, isNotNull);
    });
  });

  group('en la pantalla', () {
    Future<AuthProvider> openProfile(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = session();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => UsageProvider()),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return auth;
    }

    Future<void> goToDeleteScreen(WidgetTester tester) async {
      await tester.tap(find.text('Borrar mi cuenta'));
      await tester.pumpAndSettle();
    }

    testWidgets(
        'Marta escribe su contraseña, confirma y la cuenta se borra: vuelve a la raíz',
        (tester) async {
      final auth = await openProfile(tester);
      await goToDeleteScreen(tester);

      await tester.enterText(find.byType(TextFormField), 'seminari7');
      await tester.tap(find.widgetWithText(MetalButton, 'Borrar mi cuenta'));
      await tester.pumpAndSettle();
      expect(find.text('¿Borrar tu cuenta?'), findsOneWidget);

      await tester.tap(find.text('Borrar'));
      await tester.pumpAndSettle();

      expect(bodies.single, {'password': 'seminari7'});
      expect(auth.user, isNull);
      // Ya no está la pantalla de borrar: se ha vuelto a la primera
      expect(find.text('Tu contraseña'), findsNothing);
    });

    testWidgets(
        'sin escribir la contraseña no pasa de ahí y no pregunta nada a la API',
        (tester) async {
      await openProfile(tester);
      await goToDeleteScreen(tester);

      await tester.tap(find.widgetWithText(MetalButton, 'Borrar mi cuenta'));
      await tester.pumpAndSettle();

      expect(find.text('Escribe tu contraseña'), findsOneWidget);
      expect(find.text('¿Borrar tu cuenta?'), findsNothing);
      expect(bodies, isEmpty);
    });

    testWidgets(
        'se arrepiente: cancela y todo sigue igual, sin llamar a la API',
        (tester) async {
      final auth = await openProfile(tester);
      await goToDeleteScreen(tester);

      await tester.enterText(find.byType(TextFormField), 'seminari7');
      await tester.tap(find.widgetWithText(MetalButton, 'Borrar mi cuenta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(bodies, isEmpty);
      expect(auth.user, isNotNull);
      expect(find.text('Tu contraseña'), findsOneWidget);
    });

    testWidgets(
        'contraseña equivocada: el error sale junto al campo y la cuenta sigue igual',
        (tester) async {
      deleteFails = ApiException('La contraseña no es correcta', 400);
      final auth = await openProfile(tester);
      await goToDeleteScreen(tester);

      await tester.enterText(find.byType(TextFormField), 'mala');
      await tester.tap(find.widgetWithText(MetalButton, 'Borrar mi cuenta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrar'));
      await tester.pumpAndSettle();

      expect(find.text('La contraseña no es correcta'), findsOneWidget);
      expect(auth.user, isNotNull);
    });

    testWidgets('el único administrador: sale el aviso y no se borra',
        (tester) async {
      deleteFails = ApiException(
          'No puedes borrar la única cuenta de administrador', 409);
      final auth = await openProfile(tester);
      await goToDeleteScreen(tester);

      await tester.enterText(find.byType(TextFormField), 'seminari7');
      await tester.tap(find.widgetWithText(MetalButton, 'Borrar mi cuenta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrar'));
      await tester.pumpAndSettle();

      expect(find.text('No puedes borrar la única cuenta de administrador'),
          findsOneWidget);
      expect(auth.user, isNotNull);
    });
  });
}
