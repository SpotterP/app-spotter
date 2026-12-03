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

// Tests sencillos del texto "Última vez" del entrenamiento
void main() {
  test('series iguales se resumen como "3 x 10 con 60 kg"', () {
    final sets = [for (var i = 0; i < 3; i++) SessionSet(reps: 10, weight: 60)];

    expect(lastTimeText(sets), '3 x 10 con 60 kg');
  });

  test('series distintas se enseñan una a una', () {
    final sets = [SessionSet(reps: 10, weight: 60), SessionSet(reps: 8, weight: 62.5)];

    expect(lastTimeText(sets), '10 con 60 kg, 8 con 62.5 kg');
  });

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
    expect(lastTimeText(session.exercises.first.sets), '1 x 10 con 80 kg');
  });

  _screenTests();
}

// La pantalla de entrenar: la línea "Última vez" sale solo si ya hay historial de la rutina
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

  testWidgets('si Marta ya hizo la rutina, ve la última vez debajo del ejercicio', (tester) async {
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
    expect(find.text('Última vez: 3 x 10 con 60 kg'), findsOneWidget);
    expect(find.textContaining('50 kg'), findsNothing);
  });

  testWidgets('si nunca la ha hecho, no sale ninguna línea de última vez', (tester) async {
    await openTraining(tester, []);

    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.textContaining('Última vez'), findsNothing);
  });
}
