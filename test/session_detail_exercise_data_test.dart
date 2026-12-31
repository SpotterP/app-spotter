import 'package:app_spotter/models/progress.dart';
import 'package:flutter_test/flutter_test.dart';

// El detalle dibuja el músculo de cada ejercicio: el grupo y el músculo se leen si llegan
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
}
