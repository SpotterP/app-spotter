// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/friends_screen.dart';
import 'package:app_spotter/screens/pet_screen.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/theme_mode_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El Perfil rediseñado: mascota, amigos, objetivos y aspecto
void main() {
  late List<String> called;
  late List<Map<String, dynamic>> saved;
  // Las llamadas que fallan
  late Set<String> failing;
  late Map<String, dynamic> friends;

  Map<String, dynamic> person(String id, String name) => {'_id': id, 'name': name, 'username': id};

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    called = [];
    saved = [];
    failing = {};
    friends = {
      'friends': [person('ana', 'Ana'), person('beto', 'Beto'), person('carla', 'Carla'), person('dani', 'Dani')],
      'requests': [
        {'_id': 'r1', 'user': person('eva', 'Eva')},
        {'_id': 'r2', 'user': person('fran', 'Fran')},
      ],
      'sent': [],
    };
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
        if (failing.contains(path)) throw ApiException('Sin conexión', 0);
        if (path == '/users/me' && method == 'PUT') {
          saved.add(Map<String, dynamic>.from(body as Map));
          return {
            'user': {...userJson, ...saved.last}
          };
        }
        if (path == '/users/me') return {'user': userJson};
        if (path == '/users/me/progress/summary') return {'summary': {'weeklyStreak': 3, 'weeklyGoal': 4}};
        if (path == '/users/me/friends') return friends;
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

  testWidgets('arriba salen el @usuario, el nombre y las iniciales', (tester) async {
    await open(tester);

    expect(find.text('Marta Ruiz'), findsOneWidget);
    expect(find.text('@marta.entrena'), findsOneWidget);
    expect(find.text('MR'), findsOneWidget);
    // El email se ve al editar el perfil
    expect(find.text('marta@example.com'), findsNothing);
  });

  testWidgets('la mascota enseña etapa y semanas, y abre su pantalla', (tester) async {
    await open(tester);

    expect(find.text('Osi'), findsOneWidget);
    expect(find.text('3 semanas seguidas'), findsOneWidget);

    await tester.tap(find.text('Osi'));
    await tester.pumpAndSettle();

    expect(find.byType(PetScreen), findsOneWidget);
  });

  testWidgets('si el resumen falla no inventa un huevo y se puede reintentar', (tester) async {
    failing.add('/users/me/progress/summary');
    await open(tester);

    expect(find.text('No se ha podido cargar'), findsOneWidget);
    expect(find.text('Cumple tu semana para que nazca'), findsNothing);
    expect(find.text('Marta Ruiz'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);

    failing.clear();
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Osi'), findsOneWidget);
  });

  testWidgets('sale la primera solicitud, tres amigos y el acceso a todos', (tester) async {
    await open(tester);

    expect(find.text('Eva'), findsOneWidget);
    expect(find.text('Fran'), findsNothing);
    expect(find.text('Ver las 2 solicitudes'), findsOneWidget);
    expect(find.text('Carla'), findsOneWidget);
    expect(find.text('Dani'), findsNothing);
    expect(find.text('Grupos'), findsOneWidget);

    await tester.tap(find.text('Ver todos'));
    await tester.pumpAndSettle();

    expect(find.byType(FriendsScreen), findsOneWidget);
  });

  testWidgets('con solicitudes enviadas también se llega a la lista completa', (tester) async {
    friends = {
      'friends': [],
      'requests': [],
      'sent': [
        {'_id': 's1', 'user': person('gema', 'Gema')},
      ],
    };
    await open(tester);

    expect(find.text('Ver todos'), findsOneWidget);
  });

  testWidgets('aceptar y «Ahora no» contestan la solicitud', (tester) async {
    await open(tester);

    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(called, contains('POST /users/me/friends/r1/accept'));

    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();
    expect(called, contains('DELETE /users/me/friends/requests/r1'));
  });

  testWidgets('sin amigos dice qué hacer y «Añadir» envía la solicitud', (tester) async {
    friends = {'friends': [], 'requests': [], 'sent': []};
    await open(tester);

    expect(find.textContaining('Añade a alguien para comparar'), findsOneWidget);
    await tester.tap(find.text('Añadir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '@Aina.fit');
    await tester.tap(find.text('Enviar solicitud'));
    await tester.pumpAndSettle();

    expect(called, contains('POST /users/me/friends'));
    expect(find.text('Solicitud enviada a @aina.fit'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('los entrenos por semana se cambian con + y se guardan al pulsar Listo', (tester) async {
    await open(tester);

    await tester.tap(find.text('Entrenos por semana'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Más'));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();

    expect(saved.single, {'name': 'Marta Ruiz', 'email': 'marta@example.com', 'weeklyGoal': 5});
    expect(find.text('5 días'), findsOneWidget);
  });

  testWidgets('si no se puede guardar el objetivo, lo dice en la hoja', (tester) async {
    await open(tester);

    await tester.tap(find.text('Calorías al día'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Menos'));
    failing.add('/users/me');
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();

    expect(find.text('Sin conexión'), findsOneWidget);
    expect(find.text('Listo'), findsOneWidget);
  });

  testWidgets('el tema se cambia a Claro, Oscuro o Automático y se guarda en el móvil', (tester) async {
    final theme = await open(tester);

    for (final option in [('Oscuro', ThemeMode.dark), ('Claro', ThemeMode.light), ('Automático', ThemeMode.system)]) {
      await tester.tap(find.text(option.$1));
      await tester.pumpAndSettle();

      expect(theme.mode, option.$2);
      expect(tester.widget<ThemeModePicker>(find.byType(ThemeModePicker)).selected, option.$2);
      expect((await SharedPreferences.getInstance()).getString('themeMode'), option.$2.name);
    }
  });
}
