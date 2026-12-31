import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/utils/exercise_groups.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TrainingSession session(int day, List<SessionSet> sets) => TrainingSession(
        id: '$day',
        workoutId: null,
        startedAt: DateTime(2026, 12, day),
        exercises: [SessionExercise(id: 'e1', name: 'Remo', sets: sets)],
      );

  test('la marca va de la primera vez a la última y no cuenta el calentamiento', () {
    final history = exerciseHistory([
      session(20, [SessionSet(reps: 8, weight: 40)]),
      session(10, [SessionSet(reps: 8, weight: 60, type: 'WARMUP'), SessionSet(reps: 8, weight: 30)]),
    ]);
    final trend = trendOf(history['e1'])!;

    expect(trend.values, [30, 40]);
    expect(trend.change, 10);
    expect(trend.unit, 'kg');
  });

  test('sin peso se miden las repeticiones', () {
    final trend = trendOf(exerciseHistory([session(1, [SessionSet(reps: 6, weight: 0)])])['e1'])!;

    expect(trend.unit, 'reps');
    expect(trend.top, 6);
    expect(trendOf(null), isNull);
  });

  test('cada ejercicio va a su grupo, y lo que no se sabe a Otros', () {
    final groups = groupExercises(
      [ProgressExercise(id: 'a', name: 'A', timesDone: 1), ProgressExercise(id: 'b', name: 'B', timesDone: 1)],
      {'a': 'BACK'},
    );

    expect(groups.keys, ['BACK', 'OTHER']);
  });
}
