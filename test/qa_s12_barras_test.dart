// QA #358 (S12): el último bloque de estas pantallas no puede quedar tapado por la barra de abajo
// o el panel flotante. A 390x844 (la pantalla de Marta en la QA):
// (a) Entrenar con cuenta nueva sin rutinas: la fila «¿Cómo vienes hoy?» se ve completa por encima
//     de la barra de navegación, sin desplazar.
// (b) Perfil → Aspecto: los cuatro círculos de tema se ven enteros por encima de la barra.
// (c) Resumen del entreno: las caras de «¿Qué tal ha ido?» y la escala de molestias no quedan detrás
//     del botón fijo «Guardar entreno».
// (d) Sesión de entreno: «Aplicar» y «Mantener mi plan» de la tarjeta de Readiness no quedan medio
//     tapados por el panel de la serie (la consola inferior).
//
// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/home_screen.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/screens/session_summary_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:app_spotter/widgets/session/session_console.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'nav_bar_helpers.dart';

// La vista de 390x844 que se usa en la QA
const screenSize = Size(390, 844);

// API falsa: cuenta nueva sin rutinas, con respuestas válidas y vacías para todo lo que piden
// las pestañas y las pantallas de estas pruebas.
Future<Map<String, dynamic>> _api(String method, String path) async {
  final base = path.split('?').first;
  if (method == 'PUT') return <String, dynamic>{};
  if (base.endsWith('/history')) return {'sessions': <dynamic>[]};
  if (base.startsWith('/users/me/readiness')) return {'readiness': <String, dynamic>{}};
  return switch (base) {
    '/users/me/workouts' => {'workouts': <dynamic>[]},
    '/users/me/sessions/days' => {'days': <String>[]},
    '/users/me/progress/summary' => {'summary': <String, dynamic>{}},
    '/users/me/progress' => {'progress': <String, dynamic>{}},
    '/users/me/progress/muscles' => {'muscles': <String, dynamic>{}},
    '/users/me/meals' => {'meals': <dynamic>[]},
    '/users/me/sessions' => {'sessions': <dynamic>[], 'pagination': <String, dynamic>{}},
    '/users/me' => {'user': <String, dynamic>{}, 'profile': <String, dynamic>{}},
    '/users/me/friends' => {'friends': <dynamic>[], 'requests': <dynamic>[]},
    _ => <String, dynamic>{},
  };
}

AuthProvider _auth() {
  final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => _api(method, path));
  auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
  auth.token = 't';
  auth.refreshToken = 'r';
  return auth;
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Hanken Grotesk')..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    TrainingDraftStore.current.value = null;
  });

  // El HomeScreen completo (con la barra flotante de abajo), a 390x844
  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = screenSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: ChangeNotifierProvider<AuthProvider>.value(
          value: _auth(),
          child: MaterialApp(theme: AppTheme.dark(), home: const HomeScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Baja la lista de una pantalla hasta el final, para mirar el último bloque en reposo
  Future<void> scrollToBottom(WidgetTester tester, Finder screen) async {
    final scrollable = find.descendant(of: screen, matching: find.byType(Scrollable)).first;
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
  }

  group('S12a · Entrenar con cuenta nueva: «¿Cómo vienes hoy?» por encima de la barra', () {
    testWidgets('la fila de caras se ve completa por encima de la barra sin desplazar', (tester) async {
      await pumpHome(tester);

      // Sin desplazar: en la posición inicial de la lista
      expect(find.text('¿Cómo vienes hoy?'), findsOneWidget);

      final pill = tester.getRect(find.byKey(navBarPillKey));
      // La fila entera de caras (la tarjeta de MetalSurface que las contiene)
      final row = find.ancestor(of: find.byKey(const ValueKey('mood-5')), matching: find.byType(MetalSurface)).first;
      final rowRect = tester.getRect(row);

      expect(rowRect.top, greaterThanOrEqualTo(0), reason: 'la fila se sale por arriba ($rowRect)');
      expect(rowRect.bottom, lessThanOrEqualTo(pill.top), reason: 'la fila queda detrás de la barra ($rowRect vs $pill)');
      expect(tester.takeException(), isNull);
    });
  });

  group('S12b · Perfil → Aspecto: los cuatro círculos de tema enteros', () {
    testWidgets('los cuatro círculos se ven enteros por encima de la barra', (tester) async {
      await pumpHome(tester);
      await tapNavTab(tester, 'perfil');

      // Hasta el final de la lista: Aspecto queda mirando hacia la barra
      await scrollToBottom(tester, find.byType(ProfileScreen));

      final pill = tester.getRect(find.byKey(navBarPillKey));
      for (final label in ['Cromo', 'Neón', 'Pastel', 'Océano']) {
        expect(find.text(label), findsOneWidget, reason: label);
        final rect = tester.getRect(find.text(label));
        expect(rect.top, greaterThanOrEqualTo(0), reason: '$label se sale por arriba ($rect)');
        expect(rect.bottom, lessThanOrEqualTo(pill.top), reason: '$label queda detrás de la barra ($rect vs $pill)');
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('S12c · Resumen del entreno: caras y escala de molestias fuera del botón fijo', () {
    testWidgets('«¿Qué tal ha ido?» y la escala de molestias no quedan detrás de «Guardar entreno»', (tester) async {
      tester.view.physicalSize = screenSize;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final exercises = [
        ActiveExercise(exercise: Exercise(id: 'e1', name: 'Prensa', category: 'LEGS', muscle: 'Cuádriceps'))
          ..sets.addAll([ActiveSet(reps: 10, weight: 100), ActiveSet(reps: 10, weight: 100)]),
      ];

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () async {
                await showSessionSummary(
                  context,
                  startedAt: DateTime.now().subtract(const Duration(minutes: 45)),
                  exercises: exercises,
                );
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver el resumen'));
      await tester.pumpAndSettle();

      // Hasta el final del resumen: las caras y la escala mirando al botón fijo
      await scrollToBottom(tester, find.byType(SessionSummaryScreen));

      final save = tester.getRect(find.text('Guardar entreno'));
      // Las cinco caras de la valoración
      for (final name in ['Fatal', 'Mal', 'Normal', 'Bien', 'A tope']) {
        final rect = tester.getRect(find.text(name));
        expect(rect.bottom, lessThanOrEqualTo(save.top), reason: 'la cara «$name» queda detrás de «Guardar entreno» ($rect vs $save)');
      }
      // La escala de molestias (las siete píldoras de grupo)
      for (final name in ['Pecho', 'Espalda', 'Piernas', 'Hombros', 'Brazos', 'Core', 'Cardio']) {
        final rect = tester.getRect(find.text(name));
        expect(rect.bottom, lessThanOrEqualTo(save.top), reason: 'la molestia «$name» queda detrás de «Guardar entreno» ($rect vs $save)');
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('S12d · Sesión de entreno: los botones de Readiness por encima del panel de la serie', () {
    testWidgets('«Aplicar» y «Mantener mi plan» no quedan tapados por el panel', (tester) async {
      tester.view.physicalSize = screenSize;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final workout = Workout.fromJson({
        '_id': 'w1',
        'name': 'Pierna QA',
        'days': <String>[],
        'exercises': [
          {'exercise': {'_id': 'e1', 'name': 'Prensa', 'category': 'LEGS'}, 'sets': 4, 'reps': 10},
        ],
      });

      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
        final base = path.split('?').first;
        if (base.endsWith('/history')) return {'sessions': <dynamic>[]};
        // Readiness con propuesta: la tarjeta ofrece «Aplicar» y «Mantener mi plan»
        if (base.startsWith('/users/me/readiness')) {
          return {
            'readiness': {
              'date': '2026-12-30',
              'level': 'AMBER',
              'enoughData': true,
              'recommendation': 'REDUCE',
              'summary': 'Descanso justito.',
              'signals': <dynamic>[],
              'missing': <String>['hrv'],
              'note': '',
            },
          };
        }
        return _api(method, path);
      });
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(theme: AppTheme.dark(), home: TrainingSessionScreen(workout: workout)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aplicar'), findsOneWidget);
      expect(find.text('Mantener mi plan'), findsOneWidget);

      // El panel de la serie (la consola inferior)
      final console = tester.getRect(find.byType(SessionConsole));
      for (final label in ['Aplicar', 'Mantener mi plan']) {
        final rect = tester.getRect(find.text(label));
        expect(rect.top, greaterThanOrEqualTo(0), reason: '$label se sale por arriba ($rect)');
        expect(rect.bottom, lessThanOrEqualTo(console.top), reason: '$label queda tapado por el panel de la serie ($rect vs $console)');
      }
      expect(tester.takeException(), isNull);
    });
  });
}