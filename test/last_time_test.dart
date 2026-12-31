// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Tests sencillos de la columna "Anterior" del entrenamiento
void main() {
  test('un entrenamiento de la API guarda el id de cada ejercicio', () {
    final session = TrainingSession.fromJson({
      '_id': 's1',
      'workout': 'w1',
      'startedAt': '2026-11-20T18:00:00.000Z',
      'exercises': [
        {
          'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
          'sets': [
            {'reps': 10, 'weight': 80},
          ],
        },
      ],
    });

    expect(session.exercises.first.id, 'e1');
    expect(session.exercises.first.sets.single.weight, 80);
  });

  _screenTests();
}

// La pantalla de entrenar: "Anterior" solo tiene datos si ya hay historial de la rutina
void _screenTests() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  final workout = Workout(
    id: 'w1',
    name: 'Pierna',
    days: [],
    exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), sets: 3, reps: 10)],
  );

  // La API se sustituye por una función que devuelve las sesiones que le digamos
  Future<void> openTraining(WidgetTester tester, List<Map<String, dynamic>> sessions) async {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async => {'sessions': sessions},
    );
    auth.token = 'token';
    auth.refreshToken = 'refresh';

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('si Marta ya hizo la rutina, ve la última vez en la columna de la última vez', (tester) async {
    await openTraining(tester, [
      {
        '_id': 's2',
        'workout': 'w1',
        'startedAt': '2026-11-20T18:00:00.000Z',
        'exercises': [
          {
            'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
            'sets': [for (var i = 0; i < 3; i++) {'reps': 10, 'weight': 60}],
          },
        ],
      },
      {
        '_id': 's1',
        'workout': 'w1',
        'startedAt': '2026-11-10T18:00:00.000Z',
        'exercises': [
          {
            'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
            'sets': [{'reps': 8, 'weight': 50}],
          },
        ],
      },
    ]);

    // Sale la más nueva, no la antigua
    expect(find.text('La última vez'), findsOneWidget);
    expect(find.text('60 × 10'), findsNWidgets(3));
    expect(find.textContaining('50 ×'), findsNothing);
  });

  testWidgets('si nunca la ha hecho, no sale la columna de la última vez', (tester) async {
    await openTraining(tester, []);

    expect(find.byKey(const ValueKey('exercise-title')), findsOneWidget);
    expect(find.text('La última vez'), findsNothing);
    expect(find.textContaining(' × '), findsNWidgets(3));
  });
}
