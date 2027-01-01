// ignore_for_file: deprecated_member_use

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/register_screen.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// app-spotter#360 (S14): en un móvil de 390x844, el enlace «¿Ya tienes cuenta? Entrar» de
// Crear cuenta tenía que quedarse por debajo del borde de la pantalla y solo se veía
// haciendo scroll. Tiene que verse entero sin desplazar la pantalla.
void main() {
  testWidgets('el enlace «Entrar» se ve entero a 390x844 sin desplazarse', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    // El móvil de la tarjeta: 390x844 lógicos, escala de texto normal
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => null);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(theme: AppTheme.dark(), home: const RegisterScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // El enlace completo dentro de la pantalla, sin haber desplazado nada
    final enlace = find.text('¿Ya tienes cuenta?');
    expect(enlace, findsOneWidget);
    expect(tester.getRect(enlace).bottom, lessThanOrEqualTo(844),
        reason: '«¿Ya tienes cuenta?» tiene que caber en 390x844 sin desplazar');

    final entrar = find.widgetWithText(TextButton, 'Entrar');
    expect(entrar, findsOneWidget);
    expect(tester.getRect(entrar).bottom, lessThanOrEqualTo(844),
        reason: 'el botón «Entrar» tiene que caber en 390x844 sin desplazar');
  });
}