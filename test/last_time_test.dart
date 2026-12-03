import 'package:flutter_test/flutter_test.dart';
import 'package:app_spotter/models/progress.dart';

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
}
