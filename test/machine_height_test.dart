// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/workout_service.dart';
import 'package:app_spotter/widgets/session/console.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';
import 'session_detail_rows.dart';

// Tests de la tarjeta #331: guardar la altura de la máquina en cada ejercicio,
// mostrar la última altura de la rutina, conservarla en el borrador y verla en el detalle.
void main() {
  useAvailableRestAlert();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('TrainingDraft y SessionExercise conservan la altura de la máquina (incluido 0 y decimales)', () {
    final ex1 = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Prensa', category: 'LEGS'), height: 7.5);
    final ex2 = ActiveExercise(exercise: Exercise(id: 'e2', name: 'Polea', category: 'BACK'), height: 0);
    final ex3 = ActiveExercise(exercise: Exercise(id: 'e3', name: 'Sentadilla', category: 'LEGS'));

    final draft = TrainingDraft(
      userId: 'u1',
      workoutId: 'w1',
      workoutName: 'Pierna',
      startedAt: DateTime(2026, 12, 31, 10, 0),
      exercises: [ex1, ex2, ex3],
    );
    final restored = TrainingDraft.fromJson(draft.toJson());
    expect(restored, isNotNull);
    expect(restored!.exercises[0].height, 7.5);
    expect(restored.exercises[1].height, 0);
    expect(restored.exercises[2].height, isNull);

    final session = TrainingSession.fromJson({
      '_id': 's1',
      'startedAt': '2026-12-31T10:00:00.000Z',
      'finishedAt': '2026-12-31T10:45:00.000Z',
      'exercises': [
        {
          'exercise': {'_id': 'e1', 'name': 'Prensa'},
          'height': 7.5,
          'sets': [{'reps': 10, 'weight': 80}],
        },
        {
          'exercise': {'_id': 'e3', 'name': 'Sentadilla'},
          'sets': [{'reps': 10, 'weight': 60}],
        },
      ],
    });
    expect(session.exercises[0].height, 7.5);
    expect(session.exercises[1].height, isNull);
  });

  test('WorkoutService.saveSession envía height solo en los ejercicios donde se anotó', () async {
    Map<String, dynamic>? sentBody;
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/sessions' && method == 'POST') {
        sentBody = Map<String, dynamic>.from(body as Map);
        return {'session': {'_id': 's1', 'exercises': []}, 'newAchievements': []};
      }
      return {};
    });
    auth.token = 't';

    final ex1 = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Prensa'), height: 7.5)
      ..sets.add(ActiveSet(reps: 10, weight: 80));
    final ex2 = ActiveExercise(exercise: Exercise(id: 'e2', name: 'Curl'))
      ..sets.add(ActiveSet(reps: 12, weight: 12));

    await WorkoutService.saveSession(
      auth,
      startedAt: DateTime(2026, 12, 31, 10, 0),
      finishedAt: DateTime(2026, 12, 31, 10, 45),
      exercises: [ex1, ex2],
    );

    final exercises = sentBody!['exercises'] as List;
    expect(exercises[0]['height'], 7.5);
    expect((exercises[1] as Map).containsKey('height'), isFalse);
  });

  testWidgets('en el entrenamiento muestra la última altura usada, deja cambiarla y enviarla al guardar', (tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Map<String, dynamic>? savedBody;
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/workouts/w1/history') {
        return {
          'sessions': [
            {
              '_id': 'prev1',
              'workout': 'w1',
              'startedAt': '2026-12-20T10:00:00.000Z',
              'exercises': [
                {
                  'exercise': {'_id': 'e1', 'name': 'Prensa de piernas'},
                  'height': 7,
                  'sets': [{'reps': 10, 'weight': 80}],
                },
              ],
            },
          ],
        };
      }
      if (path == '/users/me/sessions' && method == 'POST') {
        savedBody = Map<String, dynamic>.from(body as Map);
        return {'session': {'_id': 's1', 'exercises': []}, 'newAchievements': []};
      }
      return {};
    });
    auth.token = 't';

    final workout = Workout(
      id: 'w1',
      name: 'Pierna',
      days: [],
      exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Prensa de piernas', category: 'LEGS'), sets: 2, reps: 10)],
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
      ),
    );
    await tester.pumpAndSettle();

    // En una máquina la altura está junto a lo que se carga: se ve la última usada (7)
    await tapShown(tester, find.byType(InfoRow));
    expect(find.textContaining('La última vez, 7'), findsOneWidget);

    // Abre el diálogo y apunta una media altura nueva (7,5)
    await tapShown(tester, find.byKey(const ValueKey('machine-height-e1')));
    await tester.enterText(find.byKey(const ValueKey('machine-height-input')), '7,5');
    await tapShown(tester, find.text('Guardar'));

    expect(find.descendant(of: find.byKey(const ValueKey('machine-height-e1')), matching: find.text('7,5')), findsOneWidget);
    await tapShown(tester, inSheet('Listo'));

    // Marca una serie y guarda el entrenamiento
    await tickSet(tester, weight: '80');
    await finishSession(tester);
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    // Descarta el diálogo de actualizar rutina
    if (find.text('Mantener la rutina original').evaluate().isNotEmpty) {
      await tester.tap(find.text('Mantener la rutina original'));
      await tester.pumpAndSettle();
    }

    expect(savedBody, isNotNull);
    expect((savedBody!['exercises'] as List).first['height'], 7.5);
  });

  testWidgets('SessionDetailScreen muestra la altura de la máquina junto al ejercicio', (tester) async {
    final session = TrainingSession(
      id: 's1',
      workoutId: null,
      startedAt: DateTime(2026, 12, 31, 10, 0),
      finishedAt: DateTime(2026, 12, 31, 10, 45),
      exercises: [
        SessionExercise(
          id: 'e1',
          name: 'Prensa de piernas',
          height: 7.5,
          sets: [SessionSet(reps: 10, weight: 80)],
        ),
        SessionExercise(
          id: 'e2',
          name: 'Sentadilla',
          sets: [SessionSet(reps: 10, weight: 60)],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(home: SessionDetailScreen(session: session, routineName: 'Pierna')),
    );
    await tester.pump();

    await openExerciseRows(tester);
    expect(find.text('Altura de la máquina: 7,5'), findsOneWidget);
  });
}
