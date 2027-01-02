// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/onboarding_store.dart';
import 'package:app_spotter/utils/streak_pet.dart';
import 'package:app_spotter/widgets/onboarding_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Tests de la tarjeta #321: tutorial dinámico al entrar por primera vez,
// cambio de paso sin salir de la app, elección de mascota, creación de rutina y omisión.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  AuthProvider makeAuth({
    List<Map<String, dynamic>> workouts = const [],
    List<Map<String, dynamic>> templates = const [],
    List<String>? createdRoutineNames,
    List<String>? copiedTemplateIds,
  }) {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/workouts' && method == 'GET') {
        return {'workouts': workouts};
      }
      if (path == '/users/me/workouts' && method == 'POST') {
        final name = body!['name'] as String;
        createdRoutineNames?.add(name);
        return {'workout': {'_id': 'w-new', 'name': name, 'days': [], 'exercises': []}};
      }
      if (path == '/workout-templates' && method == 'GET') {
        return {'templates': templates};
      }
      if (path.startsWith('/workout-templates/') && path.endsWith('/copy') && method == 'POST') {
        final id = path.split('/')[2];
        copiedTemplateIds?.add(id);
        return {'workout': {'_id': 'w-copy', 'name': 'Full Body', 'days': [], 'exercises': []}};
      }
      return {};
    });
    auth.token = 't';
    auth.refreshToken = 'r';
    auth.user = User.fromJson({'_id': 'u-new', 'name': 'Ali', 'email': 'ali@example.com', 'role': 'USER'});
    return auth;
  }

  Future<void> pumpGate(WidgetTester tester, AuthProvider auth, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(
          home: OnboardingGate(child: Scaffold(body: Center(child: Text('APP_HOME')))),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets('recorrido guiado completo: explica la app, cambia de paso, elige mascota y crea rutina', (tester) async {
    final created = <String>[];
    final copied = <String>[];
    final auth = makeAuth(
      workouts: const [],
      templates: const [
        {'_id': 'tpl-1', 'name': 'Full Body', 'description': 'Rutina completa de 3 días', 'exercises': []},
      ],
      createdRoutineNames: created,
      copiedTemplateIds: copied,
    );

    await pumpGate(tester, auth);

    // Paso 1: explicación inicial de la app
    expect(find.text('Paso 1 de 4'), findsOneWidget);
    expect(find.text('Bienvenido a Spotter'), findsOneWidget);
    expect(find.text('APP_HOME'), findsNothing);

    // Avanza al paso 2 sin salir de la app y cambia el contenido
    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('Paso 2 de 4'), findsOneWidget);
    expect(find.text('Elige tu mascota'), findsOneWidget);
    expect(find.text('Bienvenido a Spotter'), findsNothing);

    // Elige una mascota (Dragón) dentro del tutorial
    final family = find.byKey(ValueKey('family-${petFamily(PetSpecies.dragon).name}'));
    await tester.ensureVisible(family);
    await tester.tap(family);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('pet-dragon')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pet-dragon')));
    await tester.pumpAndSettle();
    expect(await loadPetSpecies('u-new'), PetSpecies.dragon);

    // Avanza al paso 3: crear su primera rutina
    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('Paso 3 de 4'), findsOneWidget);
    expect(find.text('Crea tu primera rutina'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('onboarding-routine-name')), 'Empuje');
    await tester.ensureVisible(find.byKey(const ValueKey('onboarding-create-routine')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-create-routine')));
    await tester.pumpAndSettle();
    expect(created, ['Empuje']);
    expect(find.text('Empuje'), findsOneWidget);

    // También puede añadir desde una plantilla
    await tester.scrollUntilVisible(find.text('Añadir'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Añadir'));
    await tester.pumpAndSettle();
    expect(copied, ['tpl-1']);

    // Avanza al paso 4 y entra en la app
    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('Paso 4 de 4'), findsOneWidget);
    expect(find.text('¡Todo listo para entrenar!'), findsOneWidget);
    expect(find.text('Tu mascota: Dragón'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();

    expect(find.text('APP_HOME'), findsOneWidget);
    expect(await OnboardingStore.isDone('u-new'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('omitir cierra el tutorial de inmediato y no vuelve a salir al reabrir', (tester) async {
    final auth = makeAuth(workouts: const []);
    await pumpGate(tester, auth);

    expect(find.text('Bienvenido a Spotter'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.pumpAndSettle();

    expect(find.text('APP_HOME'), findsOneWidget);
    expect(find.text('Bienvenido a Spotter'), findsNothing);
    expect(await OnboardingStore.isDone('u-new'), isTrue);

    // Al volver a abrir con la misma cuenta ya entra directo a la app
    await pumpGate(tester, auth);
    expect(find.text('APP_HOME'), findsOneWidget);
    expect(find.text('Bienvenido a Spotter'), findsNothing);
  });

  testWidgets('una cuenta que ya tiene rutinas entra directo a la app sin tutorial', (tester) async {
    final auth = makeAuth(workouts: const [
      {'_id': 'w1', 'name': 'Pierna', 'days': [], 'exercises': []},
    ]);
    await pumpGate(tester, auth);

    expect(find.text('APP_HOME'), findsOneWidget);
    expect(find.text('Bienvenido a Spotter'), findsNothing);
    expect(await OnboardingStore.isDone('u-new'), isTrue);
  });

  testWidgets('en móvil estrecho con letra a 1,3x no se desborda ningún paso', (tester) async {
    final auth = makeAuth(workouts: const []);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const OnboardingGate(child: Scaffold(body: Center(child: Text('APP_HOME')))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-back')));
    await tester.pumpAndSettle();
    expect(find.text('Bienvenido a Spotter'), findsOneWidget);

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('onboarding-next')));
      await tester.pumpAndSettle();
    }
    expect(find.text('APP_HOME'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
