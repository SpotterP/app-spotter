import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/widgets/session_detail_exercise.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'session_detail_rows.dart';

// El detalle dibuja el músculo de cada ejercicio: el grupo y el músculo se leen si llegan.
// Y en cada serie se ve el esfuerzo, si se apuntó
void main() {
  List<SessionExercise> read(List<Object> exercises) => TrainingSession.fromJson({
        '_id': 's1',
        'startedAt': '2026-12-31T10:00:00.000Z',
        'exercises': [
          for (final exercise in exercises) {'exercise': exercise, 'sets': []},
        ],
      }).exercises;

  test('lee el grupo y el músculo del ejercicio', () {
    final exercise = read([
      {'_id': 'e1', 'name': 'Sentadilla', 'category': 'LEGS', 'muscle': 'Cuádriceps'},
    ]).single;

    expect(exercise.category, 'LEGS');
    expect(exercise.muscle, 'Cuádriceps');
  });

  test('sin esos datos, o con otro tipo, quedan a null', () {
    final exercises = read([
      {'_id': 'e1', 'name': 'Prensa'},
      {'_id': 'e2', 'name': 'Remo', 'category': 3, 'muscle': null},
    ]);

    expect(exercises.map((e) => e.category), [null, null]);
    expect(exercises.map((e) => e.muscle), [null, null]);
  });

  test('un ejercicio que llega solo como id se salta sin fallar', () {
    expect(read(['e1']), isEmpty);
  });

  testWidgets('la serie dice el esfuerzo que se apuntó, y nada si no se apuntó', (tester) async {
    final session = TrainingSession.fromJson({
      '_id': 's1',
      'startedAt': '2026-12-31T10:00:00.000Z',
      'exercises': [
        {
          'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
          'sets': [
            {'reps': 10, 'weight': 60, 'rpe': 8},
            {'reps': 8, 'weight': 65, 'type': 'FAILURE', 'rpe': 10},
            {'reps': 12, 'weight': 40},
          ],
        },
      ],
    });
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SessionDetailExercises(session: session))));
    await openExerciseRows(tester);

    expect(find.text('60 kg × 10, esfuerzo 8'), findsOneWidget);
    expect(find.text('65 kg × 8 al fallo, esfuerzo 10'), findsOneWidget);
    expect(find.text('40 kg × 12'), findsOneWidget);
  });
}
