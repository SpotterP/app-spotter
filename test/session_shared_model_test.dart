import 'package:app_spotter/models/progress.dart';
import 'package:flutter_test/flutter_test.dart';

// La API dice si un entrenamiento ya tiene enlace para compartir (campo "shared")
void main() {
  Map<String, dynamic> json([Map<String, dynamic> extra = const {}]) => {
        '_id': 's1',
        'startedAt': '2026-11-20T10:00:00.000Z',
        'exercises': [],
        ...extra,
      };

  test('con shared: true el entrenamiento está compartido', () {
    expect(TrainingSession.fromJson(json({'shared': true})).shared, isTrue);
  });

  test('sin el campo (API antigua) no está compartido', () {
    expect(TrainingSession.fromJson(json()).shared, isFalse);
  });

  test('un valor que no es booleano cuenta como no compartido', () {
    expect(TrainingSession.fromJson(json({'shared': 'yes'})).shared, isFalse);
  });

  test('withShared cambia solo shared y copia lo demás', () {
    final original = TrainingSession.fromJson(json({
      'workout': 'w1',
      'finishedAt': '2026-11-20T11:00:00.000Z',
      'note': 'Bien',
      'rating': 4,
      'caloriesBurned': 300,
      'soreness': [
        {'category': 'legs', 'level': 2}
      ],
      'exercises': [
        {
          'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
          'sets': [
            {'reps': 5, 'weight': 100}
          ],
        }
      ],
    }));

    final copy = original.withShared(true);

    expect(copy.shared, isTrue);
    expect(original.shared, isFalse);
    expect(copy.id, original.id);
    expect(copy.workoutId, original.workoutId);
    expect(copy.startedAt, original.startedAt);
    expect(copy.finishedAt, original.finishedAt);
    expect(copy.note, original.note);
    expect(copy.rating, original.rating);
    expect(copy.caloriesBurned, original.caloriesBurned);
    expect(copy.soreness, same(original.soreness));
    expect(copy.exercises, same(original.exercises));
    expect(copy.withShared(false).shared, isFalse);
  });
}
