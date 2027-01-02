// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/achievements.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/achievements_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Los logros por pesos clave (tarjeta #137): la pantalla Logros y el aviso al terminar un entrenamiento
void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('un logro nuevo y los logros de un ejercicio se leen de la API', () {
    final nuevo = NewAchievement.fromJson({'exercise': {'_id': 'e1', 'name': 'Press banca'}, 'weight': 50});
    expect(nuevo.name, 'Press banca');
    expect(nuevo.weight, 50);

    final item = ExerciseAchievements.fromJson({
      'exercise': {'_id': 'e1', 'name': 'Press banca'},
      'bestWeight': 100,
      'unlocked': [
        {'weight': 50, 'date': '2026-11-02T10:00:00.000Z'},
        {'weight': 100, 'date': '2026-11-20T10:00:00.000Z'},
      ],
      'next': null,
    });
    expect(item.unlocked.map((u) => u.weight), [50, 100]);
    expect(item.next, isNull);
  });

  group('pantalla Logros', () {
    Future<void> open(WidgetTester tester, Future<dynamic> Function() reply) async {
      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) => reply());
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: AchievementsScreen())),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('veo las medallas de 50 y 100 kg con su fecha y el siguiente hito', (tester) async {
      await open(tester, () async => {
            'achievements': [
              {
                'exercise': {'_id': 'e1', 'name': 'Press banca'},
                'bestWeight': 100,
                'unlocked': [
                  {'weight': 50, 'date': '2026-11-02T12:00:00.000Z'},
                  {'weight': 100, 'date': '2026-11-20T12:00:00.000Z'},
                ],
                'next': 125,
              },
            ],
          });

      expect(find.text('Press banca'), findsOneWidget);
      expect(find.text('50 kg'), findsOneWidget);
      expect(find.text('100 kg'), findsOneWidget);
      expect(find.text('2/11/2026'), findsOneWidget);
      expect(find.text('20/11/2026'), findsOneWidget);
      expect(find.text('Siguiente: 125 kg'), findsOneWidget);
    });

    testWidgets('si ya tiene todos los hitos, lo dice', (tester) async {
      await open(tester, () async => {
            'achievements': [
              {
                'exercise': {'_id': 'e1', 'name': 'Press banca'},
                'bestWeight': 200,
                'unlocked': [
                  {'weight': 200, 'date': '2026-11-20T12:00:00.000Z'},
                ],
                'next': null,
              },
            ],
          });

      expect(find.text('Los tienes todos'), findsOneWidget);
    });

    testWidgets('sin entrenamientos sale un mensaje que anima a entrenar', (tester) async {
      await open(tester, () async => {'achievements': <dynamic>[]});

      expect(find.textContaining('Aún no tienes logros'), findsOneWidget);
    });

    testWidgets('si no se pueden cargar, sale el mensaje de error', (tester) async {
      await open(tester, () async => throw ApiException('Sin conexión con el servidor', 0));

      expect(find.text('Sin conexión con el servidor'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('las tarjetas son compactas (caben más de 6 en un móvil) y distinguen ejercicios con y sin medallas', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await open(
        tester,
        () async => {
          'achievements': [
            {
              'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
              'bestWeight': 75,
              'unlocked': [
                {'weight': 25, 'date': '2026-10-01T12:00:00.000Z'},
                {'weight': 50, 'date': '2026-10-15T12:00:00.000Z'},
                {'weight': 75, 'date': '2026-11-01T12:00:00.000Z'},
              ],
              'next': 100,
            },
            for (var i = 2; i <= 8; i++)
              {
                'exercise': {'_id': 'e$i', 'name': 'Ejercicio $i'},
                'bestWeight': 20,
                'unlocked': <dynamic>[],
                'next': 25,
              },
          ],
        },
      );

      // En un móvil de 844 px caben al menos 6 tarjetas completas sin desplazar
      final visibleCards = find.byType(Card).evaluate().where((e) {
        final box = e.renderObject! as RenderBox;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        return rect.bottom <= 844;
      }).length;
      expect(visibleCards, greaterThanOrEqualTo(6));
      expect(find.text('25 kg'), findsOneWidget);
      expect(find.text('50 kg'), findsOneWidget);
      expect(find.text('75 kg'), findsOneWidget);
      expect(find.text('Siguiente: 100 kg'), findsOneWidget);
      expect(find.text('Todavía sin medallas'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('al terminar el entrenamiento', () {
    // Apunta una serie de 60 kg y la guarda. `achievements` es lo que contesta el servidor en newAchievements
    Future<void> finish(WidgetTester tester, {required List<Map<String, dynamic>> achievements}) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (method == 'POST') {
            return {
              'session': {
                'exercises': [
                  {
                    'exercise': 'e1',
                    'sets': [
                      {'reps': 10, 'weight': 60, 'isRecord': false},
                    ],
                  },
                ],
              },
              'newAchievements': achievements,
            };
          }
          return {'sessions': <dynamic>[]};
        },
      );
      auth.token = 'token';
      auth.refreshToken = 'refresh';

      final workout = Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), sets: 3, reps: 10)],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
        ),
      );
      await tester.pumpAndSettle();

      await tickSet(tester, weight: '60');

      await finishSession(tester);
      await tester.tap(find.text('Guardar entreno'));
      await tester.pumpAndSettle();
      // Al venir de una rutina se pregunta qué hacer con ella: estos tests la mantienen
      await tester.tap(find.text('Mantener la rutina original'));
      await tester.pumpAndSettle();
    }

    testWidgets('si consigue un logro, sale el aviso con el peso y el ejercicio', (tester) async {
      await finish(tester, achievements: [
        {'exercise': {'_id': 'e1', 'name': 'Sentadilla'}, 'weight': 50},
        {'exercise': {'_id': 'e1', 'name': 'Sentadilla'}, 'weight': 75},
      ]);

      // Las tarjetas van dentro de la pantalla de marcas, no en un diálogo (#354)
      expect(find.text('Nuevo logro'), findsNWidgets(2));
      expect(find.text('50 kg en Sentadilla'), findsOneWidget);
      expect(find.text('75 kg en Sentadilla'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('¡Nuevo logro!'), findsNothing);

      await tester.tap(find.text('Genial'));
      await tester.pumpAndSettle();

      expect(find.text('50 kg en Sentadilla'), findsNothing);
    });

    testWidgets('si no llega a ningún hito nuevo, no sale ninguna tarjeta de logro', (tester) async {
      await finish(tester, achievements: []);

      // El entreno guardado sí abre su pantalla, pero para la foto, sin logro que enseñar (#376)
      expect(find.text('Entreno guardado'), findsOneWidget);
      expect(find.text('Nuevo logro'), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
