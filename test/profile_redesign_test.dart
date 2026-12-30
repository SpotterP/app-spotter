// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/friends_screen.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:app_spotter/widgets/odometer_text.dart';
import 'package:app_spotter/widgets/profile_stats.dart';
import 'package:app_spotter/widgets/theme_mode_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El Perfil rediseñado: cifras, accesos a Comidas y Amigos, secciones y tema (tarjeta ROC-10)
void main() {
  late List<String> called;
  // Si es true, las llamadas de las cifras fallan
  late bool numbersFail;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    called = [];
    numbersFail = false;
  });

  final userJson = {
    '_id': 'u1',
    'name': 'Marta Ruiz',
    'email': 'marta@example.com',
    'username': 'marta.entrena',
    'role': 'USER',
    'calorieGoal': 2200,
  };

  Future<ThemeProvider> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        called.add('$method $path');
        if (path == '/users/me') return {'user': userJson};
        if (path.startsWith('/users/me/sessions')) {
          return {'sessions': [], 'pagination': {'page': 1, 'limit': 20, 'total': 0}};
        }
        if (numbersFail) throw ApiException('Sin conexión', 0);
        if (path == '/users/me/progress/summary') return {'summary': {'weeklyStreak': 3, 'weeklyGoal': 4}};
        if (path == '/users/me/progress') return {'progress': {'totalSessions': 42}};
        if (path.startsWith('/users/me/meals')) return {'date': dayKey(DateTime.now()), 'meals': [], 'totalCalories': 1450};
        if (path == '/users/me/friends') {
          return {
            'friends': [
              {'_id': 'a', 'name': 'Ana'},
              {'_id': 'b', 'name': 'Beto'},
              {'_id': 'c', 'name': 'Carla'},
            ],
            'requests': [
              {'_id': 'r1', 'user': {'_id': 'd', 'name': 'Dani'}},
            ],
            'sent': [],
          };
        }
        return <String, dynamic>{};
      },
    );
    auth.user = User.fromJson(userJson);
    auth.token = 't';
    auth.refreshToken = 'r';
    final theme = ThemeProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ThemeProvider>.value(value: theme),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return theme;
  }

  testWidgets('arriba salen el nombre, el @usuario y el email', (tester) async {
    await open(tester);

    expect(find.text('Marta Ruiz'), findsOneWidget);
    expect(find.text('@marta.entrena'), findsOneWidget);
    expect(find.text('marta@example.com'), findsOneWidget);
    expect(find.text('MR'), findsOneWidget);
  });

  testWidgets('las cifras: racha en semanas, objetivo por semana y entrenos', (tester) async {
    await open(tester);

    expect(find.text('RACHA'), findsOneWidget);
    expect(find.text('sem'), findsOneWidget);
    expect(find.text('OBJETIVO'), findsOneWidget);
    expect(find.text('/sem'), findsOneWidget);
    expect(find.text('ENTRENOS'), findsOneWidget);
    // Las cifras rodan como odómetro: se comprueban los valores del KPI
    expect(
      tester
          .widgetList<OdometerText>(find.descendant(of: find.byType(ProfileStats), matching: find.byType(OdometerText)))
          .map((o) => o.value),
      ['3', '4', '42'],
    );
  });

  testWidgets('si las cifras no cargan, salen guiones y el perfil sigue usable', (tester) async {
    numbersFail = true;
    await open(tester);

    expect(find.text('—'), findsNWidgets(3));
    expect(find.text('Marta Ruiz'), findsOneWidget);
    expect(find.text('Comidas'), findsNothing);
    expect(find.text('Amigos'), findsOneWidget);
  });

  testWidgets('no duplica la tarjeta de Comidas en Perfil (ya tiene pestaña propia)', (tester) async {
    await open(tester);

    expect(find.text('Comidas'), findsNothing);
  });

  testWidgets('el acceso a Amigos enseña amigos y solicitudes y abre Amigos', (tester) async {
    await open(tester);

    expect(find.text('3 amigos · 1 solicitud'), findsOneWidget);
    // La insignia con las solicitudes pendientes
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('Amigos'));
    await tester.pumpAndSettle();

    expect(find.byType(FriendsScreen), findsOneWidget);
  });

  testWidgets('salen las secciones Cuenta, Preferencias, Tus datos y Zona peligrosa', (tester) async {
    await open(tester);

    for (final title in ['Mis entrenos', 'CUENTA', 'PREFERENCIAS', 'TUS DATOS', 'ZONA PELIGROSA']) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('Editar perfil'), findsOneWidget);
    expect(find.text('Cambiar contraseña'), findsOneWidget);
    expect(find.text('Recordatorio de entreno'), findsOneWidget);
    expect(find.text('Descargar mis datos'), findsOneWidget);
    expect(find.text('Importar mis datos'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
    expect(find.text('Borrar mi cuenta'), findsOneWidget);
    expect(find.text('Te pediremos la contraseña y una segunda confirmación.'), findsOneWidget);
  });

  testWidgets('el tema se cambia a Claro, Oscuro o Sistema y se guarda en el móvil', (tester) async {
    final theme = await open(tester);

    for (final option in [('Oscuro', ThemeMode.dark), ('Claro', ThemeMode.light), ('Sistema', ThemeMode.system)]) {
      await tester.tap(find.text(option.$1));
      await tester.pumpAndSettle();

      expect(theme.mode, option.$2);
      expect(tester.widget<ThemeModePicker>(find.byType(ThemeModePicker)).selected, option.$2);
      expect((await SharedPreferences.getInstance()).getString('themeMode'), option.$2.name);
    }
  });
}
