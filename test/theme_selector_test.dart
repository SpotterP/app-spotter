// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/widgets/theme_mode_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El selector de Tema del perfil en un móvil estrecho (tarjeta #115)
void main() {
  // La tipografía de verdad de la app: con la de los tests (Ahem) las letras miden otra cosa y el fallo no se ve
  setUpAll(() async {
    final loader = FontLoader('Hanken Grotesk')
      ..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<ThemeProvider> openProfile(WidgetTester tester) async {
    // Un móvil de 390 píxeles de ancho (alto de sobra para ver todo el perfil sin desplazar)
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async =>
            {'user': <String, dynamic>{}});
    auth.user = User.fromJson({
      '_id': 'u1',
      'name': 'Marta Pérez',
      'email': 'marta@example.com',
      'role': 'USER'
    });
    final theme = ThemeProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ThemeProvider>.value(value: theme),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return theme;
  }

  testWidgets(
      'en 390 píxeles de ancho, Claro, Oscuro y Automático se leen cada uno en una línea',
      (tester) async {
    await openProfile(tester);

    final claro = tester.getSize(find.text('Claro')).height;
    expect(tester.getSize(find.text('Oscuro')).height, claro);
    expect(tester.getSize(find.text('Automático')).height, claro);
  });

  testWidgets('sigue pudiendo cambiar el tema: elige Oscuro y queda marcado',
      (tester) async {
    final theme = await openProfile(tester);

    await tester.tap(find.text('Oscuro'));
    await tester.pumpAndSettle();

    expect(theme.mode, ThemeMode.dark);
    final selector = tester.widget<ThemeModePicker>(find.byType(ThemeModePicker));
    expect(selector.selected, ThemeMode.dark);
  });
}
