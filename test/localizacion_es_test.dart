// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/main.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// app-spotter#351 (S5): los textos que trae Material (el selector de hora, la flecha de
// volver, cancelar/aceptar) tienen que salir en español. La app entera se prueba con el
// MaterialApp de verdad (MyApp), con una API falsa y sin sesión: arranca en el login.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'shareUsage': false});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> openApp(WidgetTester tester) async {
    // Sin sesión: la app arranca en la pantalla de entrar
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => null);

    await tester.pumpWidget(MyApp(auth: auth));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  }

  testWidgets('la flecha de volver y los botones de Material se anuncian en español', (tester) async {
    await openApp(tester);

    final context = tester.element(find.byType(LoginScreen));
    final labels = MaterialLocalizations.of(context);

    // La tarjeta #351: el lector de pantalla leía «Back» a la flecha de volver.
    // Con flutter_localizations se anuncia en español; la traducción oficial es-ES de
    // Material es «Atrás» (la tarjeta pedía «Volver»: ver el handoff)
    expect(labels.backButtonTooltip, isNot('Back'));
    expect(labels.backButtonTooltip, 'Atrás');
    // Y el resto de textos propios de Material, también en español
    expect(labels.okButtonLabel, 'ACEPTAR');
    expect(labels.cancelButtonLabel, 'Cancelar');
    expect(labels.closeButtonTooltip, 'Cerrar');
  });

  testWidgets('el selector de hora sale en español', (tester) async {
    await openApp(tester);

    // El mismo selector que usa el recordatorio de suplementos («Elegir hora»)
    final context = tester.element(find.byType(LoginScreen));
    showTimePicker(context: context, initialTime: const TimeOfDay(hour: 8, minute: 30));
    // Se deja correr la entrada del diálogo con un tiempo acotado (no pumpAndSettle:
    // el diálogo sigue encadenando fotogramas y el test se colgaría)
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Título, cancelar y aceptar en español, no «Select time» / «Cancel» / «OK»
    expect(find.text('Seleccionar hora'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
    expect(find.text('ACEPTAR'), findsOneWidget);
    expect(find.text('Select time'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('OK'), findsNothing);
  });
}