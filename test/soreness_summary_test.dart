import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/soreness.dart';
import 'package:app_spotter/utils/soreness_summary.dart';
import 'package:flutter_test/flutter_test.dart';

// Un entrenamiento de prueba con sus molestias
TrainingSession session(String id, DateTime start, [List<Soreness> soreness = const []]) {
  return TrainingSession(id: id, workoutId: null, startedAt: start, exercises: [], soreness: soreness);
}

void main() {
  final now = DateTime(2026, 12, 5);

  group('molestias del último mes', () {
    test('cuenta en cuántos entrenamientos salió cada grupo y el nivel más alto', () {
      final result = sorenessLastDays([
        session('s1', DateTime(2026, 12, 1), [Soreness(category: 'LEGS', level: 2)]),
        session('s2', DateTime(2026, 11, 28), [Soreness(category: 'LEGS', level: 4), Soreness(category: 'BACK', level: 1)]),
        session('s3', DateTime(2026, 11, 25), [Soreness(category: 'LEGS', level: 3)]),
      ], now);

      expect(result.map((s) => s.category), ['LEGS', 'BACK']);
      expect(result.first.sessions, 3);
      expect(result.first.maxLevel, 4);
      expect(result.last.sessions, 1);
    });

    test('con las mismas veces sale antes el de más nivel', () {
      final result = sorenessLastDays([
        session('s1', DateTime(2026, 12, 1), [Soreness(category: 'CHEST', level: 1), Soreness(category: 'ARMS', level: 5)]),
      ], now);

      expect(result.map((s) => s.category), ['ARMS', 'CHEST']);
    });

    test('no cuenta los entrenamientos de hace más de 30 días', () {
      final result = sorenessLastDays([
        session('viejo', DateTime(2026, 10, 1), [Soreness(category: 'LEGS', level: 5)]),
      ], now);

      expect(result, isEmpty);
    });

    test('sin molestias o sin entrenamientos, la lista queda vacía', () {
      expect(sorenessLastDays([], now), isEmpty);
      expect(sorenessLastDays([session('s1', DateTime(2026, 12, 1))], now), isEmpty);
    });
  });

  group('molestia repetida', () {
    final legs = [Soreness(category: 'LEGS', level: 2)];

    test('un grupo que duele en los 3 últimos entrenamientos sale', () {
      final result = repeatedSoreness([
        session('s3', DateTime(2026, 12, 3), legs),
        session('s1', DateTime(2026, 12, 1), legs),
        session('s2', DateTime(2026, 12, 2), [...legs, Soreness(category: 'BACK', level: 1)]),
      ]);

      expect(result, ['LEGS']);
    });

    test('si uno de los 3 últimos no tiene la molestia, no sale', () {
      final result = repeatedSoreness([
        session('s3', DateTime(2026, 12, 3), legs),
        session('s2', DateTime(2026, 12, 2)),
        session('s1', DateTime(2026, 12, 1), legs),
      ]);

      expect(result, isEmpty);
    });

    test('solo miran los 3 últimos: uno antiguo con molestia no cuenta', () {
      final result = repeatedSoreness([
        session('s4', DateTime(2026, 12, 4)),
        session('s3', DateTime(2026, 12, 3), legs),
        session('s2', DateTime(2026, 12, 2), legs),
        session('s1', DateTime(2026, 12, 1), legs),
      ]);

      expect(result, isEmpty);
    });

    test('con menos de 3 entrenamientos no hay aviso', () {
      expect(repeatedSoreness([session('s2', DateTime(2026, 12, 2), legs), session('s1', DateTime(2026, 12, 1), legs)]), isEmpty);
    });
  });
}
