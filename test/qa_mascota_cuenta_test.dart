// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/home_screen.dart';
import 'package:app_spotter/screens/onboarding_screen.dart';
import 'package:app_spotter/screens/pet_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/pet_service.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/utils/streak_pet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// app-spotter#364 (S18): la mascota elegida se guarda en la cuenta (GET/PUT /users/me/pet),
// no solo en SharedPreferences. SharedPreferences queda como caché local: al iniciar sesión
// en otro dispositivo (prefs vacías) se carga la de la cuenta, y si la cuenta todavía no
// tiene mascota se sube la elegida en el dispositivo.
typedef FakeApi = Future<dynamic> Function(String path, String method, Map<String, dynamic>? body);

void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  AuthProvider authWith(FakeApi api) {
    final auth =
        AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => api(path, method, body));
    auth.token = 't';
    auth.refreshToken = 'r';
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    return auth;
  }

  // Lo mínimo que contestan las pestañas de HomeScreen para cargar sin datos (como en training_bar_test.dart)
  Map<String, dynamic> homeDefaults(String route) => switch (route) {
        '/users/me' => {
          'user': {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER'}
        },
        '/users/me/progress' => {
          'progress': {'totalSessions': 0, 'trainedDays': <dynamic>[], 'exercises': <dynamic>[]}
        },
        '/users/me/progress/summary' => {
          'summary': {'streak': 0, 'records': <dynamic>[], 'weeks': <dynamic>[]},
        },
        '/users/me/meals' => {'date': '2026-12-05', 'meals': <dynamic>[], 'totalCalories': 0},
        _ => {
          'sessions': <dynamic>[],
          'workouts': <dynamic>[]
        },
      };

  group('PetService con la API simulada', () {
    test('al iniciar sesión en otro dispositivo (prefs vacías) se carga la mascota de la cuenta', () async {
      final auth = authWith((path, method, body) async {
        if (path == '/users/me/pet' && method == 'GET') {
          return {
            'pet': {'id': 'dragon', 'name': 'Dragón', 'style': 'masculino'}
          };
        }
        throw ApiException('La API en memoria no conoce $method $path', 404);
      });
      addTearDown(auth.dispose);

      final species = await PetService.syncPetSpecies(auth);

      expect(species, PetSpecies.dragon);
      // SharedPreferences sigue siendo la caché local: las tarjetas que la leen ven la de la cuenta
      expect(await loadPetSpecies('u1'), PetSpecies.dragon);
    });

    test('si la cuenta aún no tiene mascota, se sube la elegida en el dispositivo', () async {
      SharedPreferences.setMockInitialValues({'petSpecies.u1': 'panda'});
      final puts = <Map<String, dynamic>>[];
      final auth = authWith((path, method, body) async {
        if (path == '/users/me/pet' && method == 'GET') return {'pet': null};
        if (path == '/users/me/pet' && method == 'PUT') {
          puts.add(Map<String, dynamic>.from(body!));
          return {
            'pet': {'id': 'panda', 'name': 'Panda', 'style': 'mono'}
          };
        }
        throw ApiException('La API en memoria no conoce $method $path', 404);
      });
      addTearDown(auth.dispose);

      final species = await PetService.syncPetSpecies(auth);

      expect(puts, [
        {'species': 'panda'}
      ]);
      expect(species, PetSpecies.panda);
      expect(await loadPetSpecies('u1'), PetSpecies.panda);
    });

    test('si la cuenta y el dispositivo no tienen mascota, se queda la de por defecto y no sube nada', () async {
      final puts = <Map<String, dynamic>>[];
      final auth = authWith((path, method, body) async {
        if (path == '/users/me/pet' && method == 'GET') return {'pet': null};
        if (path == '/users/me/pet' && method == 'PUT') {
          puts.add(Map<String, dynamic>.from(body!));
          return {'pet': null};
        }
        throw ApiException('La API en memoria no conoce $method $path', 404);
      });
      addTearDown(auth.dispose);

      final species = await PetService.syncPetSpecies(auth);

      expect(species, PetSpecies.osi);
      expect(puts, isEmpty);
    });

    test('si la API no responde, se conserva la elección del dispositivo', () async {
      SharedPreferences.setMockInitialValues({'petSpecies.u1': 'lobo'});
      final auth = authWith((path, method, body) async => throw ApiException('No se puede conectar', 0));
      addTearDown(auth.dispose);

      final species = await PetService.syncPetSpecies(auth);

      expect(species, PetSpecies.lobo);
    });
  });

  group('la cuenta se toca desde las pantallas', () {
    testWidgets('Home: al entrar en un dispositivo con prefs vacías se carga la de la cuenta', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final puts = <Map<String, dynamic>>[];
      final auth = authWith((path, method, body) async {
        final route = path.split('?').first;
        if (route == '/users/me/pet') {
          if (method == 'GET') {
            return {
              'pet': {'id': 'dragon', 'name': 'Dragón', 'style': 'masculino'}
            };
          }
          puts.add(Map<String, dynamic>.from(body!));
          return {'pet': null};
        }
        return homeDefaults(route);
      });
      addTearDown(auth.dispose);

      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 500));

      expect(await loadPetSpecies('u1'), PetSpecies.dragon,
          reason: 'la mascota de la cuenta debería llegar a la caché local al entrar');
      expect(puts, isEmpty, reason: 'la cuenta ya tenía mascota: no se sube nada');
    });

    testWidgets('Home: si la cuenta no tiene mascota todavía, se sube la elegida en el dispositivo', (tester) async {
      SharedPreferences.setMockInitialValues({'petSpecies.u1': 'panda'});
      final puts = <Map<String, dynamic>>[];
      final auth = authWith((path, method, body) async {
        final route = path.split('?').first;
        if (route == '/users/me/pet') {
          if (method == 'GET') return {'pet': null};
          puts.add(Map<String, dynamic>.from(body!));
          return {
            'pet': {'id': 'panda', 'name': 'Panda', 'style': 'mono'}
          };
        }
        return homeDefaults(route);
      });
      addTearDown(auth.dispose);

      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 500));

      expect(puts, [
        {'species': 'panda'}
      ]);
      expect(await loadPetSpecies('u1'), PetSpecies.panda);
    });

    testWidgets('Tu mascota: elegir una compañía también la guarda en la cuenta', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final puts = <Map<String, dynamic>>[];
      final auth = authWith((path, method, body) async {
        if (path == '/users/me/pet' && method == 'PUT') {
          puts.add(Map<String, dynamic>.from(body!));
          return {
            'pet': {'id': body['species'], 'name': 'Panda', 'style': 'mono'}
          };
        }
        throw ApiException('La API en memoria no conoce $method $path', 404);
      });
      addTearDown(auth.dispose);

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: PetScreen(
            summary: ProgressSummary(
                streak: 0, weeklyStreak: 3, weekSessions: 2, weeklyGoal: 4, records: [], weeks: []),
            userId: 'u1',
          ),
        ),
      ));
      await tester.pumpAndSettle();

      // El panda está en la familia «Monas»: primero se abre esa familia
      await tester.ensureVisible(find.byKey(const ValueKey('family-cute')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('family-cute')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('pet-panda')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pet-panda')));
      await tester.pumpAndSettle();

      expect(puts, [
        {'species': 'panda'}
      ]);
      expect(await loadPetSpecies('u1'), PetSpecies.panda);
    });

    testWidgets('el tutorial de bienvenida también guarda la mascota elegida en la cuenta', (tester) async {
      final puts = <Map<String, dynamic>>[];
      final auth = authWith((path, method, body) async {
        if (path == '/users/me/pet' && method == 'PUT') {
          puts.add(Map<String, dynamic>.from(body!));
          return {
            'pet': {'id': body['species'], 'name': 'Dragón', 'style': 'masculino'}
          };
        }
        return homeDefaults(path.split('?').first);
      });
      addTearDown(auth.dispose);

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(home: OnboardingScreen(onFinish: () {})),
      ));
      await tester.pumpAndSettle();

      // Paso 2: elegir mascota
      await tester.tap(find.byKey(const ValueKey('onboarding-next')));
      await tester.pumpAndSettle();
      final family = find.byKey(ValueKey('family-${petFamily(PetSpecies.dragon).name}'));
      await tester.ensureVisible(family);
      await tester.tap(family);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('pet-dragon')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pet-dragon')));
      await tester.pumpAndSettle();

      expect(puts, isNotEmpty);
      expect(puts.last, {'species': 'dragon'});
      expect(await loadPetSpecies('u1'), PetSpecies.dragon);
    });
  });
}