// ignore_for_file: deprecated_member_use

import 'package:app_spotter/config/environment.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/forgot_password_screen.dart';
import 'package:app_spotter/screens/login_screen.dart';
import 'package:app_spotter/screens/register_screen.dart';
import 'package:app_spotter/screens/reset_password_screen.dart';
import 'package:app_spotter/widgets/google_sign_in_section.dart';
import 'package:app_spotter/widgets/spotter_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El acceso rediseñado (pantalla 16 del mockup): los textos nuevos del login y que el registro y la
// recuperación de contraseña sigan el mismo aspecto. La API es falsa.
void main() {
  Future<void> open(WidgetTester tester, Widget screen) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => null);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(home: screen)),
    );
    await tester.pumpAndSettle();
  }

  // La etiqueta va encima del cuadro: el campo se busca por ella
  Finder field(String label) => find.descendant(of: find.widgetWithText(AccessField, label), matching: find.byType(TextFormField));

  tearDown(() => Environment.googleEnabledOverride = null);

  testWidgets('el login enseña los textos del mockup', (tester) async {
    Environment.googleEnabledOverride = true;
    await open(tester, const LoginScreen());

    expect(find.byType(SpotterLogo), findsOneWidget);
    // El título va en mayúsculas, como en el mockup
    expect(find.text('ENTRA A ENTRENAR'), findsOneWidget);
    expect(field('Email'), findsOneWidget);
    expect(field('Contraseña'), findsOneWidget);

    // Las etiquetas van encima de los cuadros, no dentro: el cuadro no lleva etiqueta propia
    final emailLabel = tester.getTopLeft(find.widgetWithText(AccessField, 'Email').first);
    final emailBox = tester.getTopLeft(field('Email'));
    expect(emailBox.dy, greaterThan(emailLabel.dy));
    expect(tester.widget<TextField>(find.descendant(of: field('Email'), matching: find.byType(TextField))).decoration?.labelText, isNull);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('He olvidado mi contraseña'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Entrar'), findsOneWidget);
    expect(find.text('o'), findsOneWidget);
    expect(find.text('Entrar con Google'), findsOneWidget);
    expect(find.text('¿No tienes cuenta?'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Crear cuenta'), findsOneWidget);

    // Los textos de antes ya no están
    expect(find.text('Iniciar sesión'), findsNothing);
    expect(find.text('¿Has olvidado la contraseña?'), findsNothing);
    expect(find.text('¿No tienes cuenta? Regístrate'), findsNothing);
  });

  testWidgets('sin Google el login no enseña la "o" ni el botón', (tester) async {
    Environment.googleEnabledOverride = false;
    await open(tester, const LoginScreen());

    expect(find.text('o'), findsNothing);
    expect(find.text('Entrar con Google'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Entrar'), findsOneWidget);
  });

  testWidgets('"He olvidado mi contraseña" abre la recuperación', (tester) async {
    Environment.googleEnabledOverride = false;
    await open(tester, const LoginScreen());

    await tester.tap(find.text('He olvidado mi contraseña'));
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
  });

  testWidgets('el registro sigue el mismo aspecto: logo, título, campos y enlace a entrar', (tester) async {
    Environment.googleEnabledOverride = false;
    await open(tester, const RegisterScreen());

    expect(find.byType(SpotterLogo), findsOneWidget);
    expect(find.text('CREA TU CUENTA'), findsOneWidget);
    expect(field('Nombre'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Crear cuenta'), findsOneWidget);
    expect(find.text('¿Ya tienes cuenta?'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Entrar'), findsOneWidget);
  });

  testWidgets('recuperar contraseña y contraseña nueva llevan el logo', (tester) async {
    await open(tester, const ForgotPasswordScreen());
    expect(find.byType(SpotterLogo), findsOneWidget);
    expect(find.text('Recuperar contraseña'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Enviar correo'), findsOneWidget);

    await open(tester, const ResetPasswordScreen());
    expect(find.byType(SpotterLogo), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Cambiar contraseña'), findsOneWidget);
  });
}
