import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/period_muscles.dart';
import 'package:flutter_test/flutter_test.dart';

// Tests sencillos de los periodos (semana y mes), de los tonos y de la lectura de lo que manda la API
void main() {
  // Miércoles 2 de diciembre de 2026
  final wednesday = DateTime(2026, 12, 2, 20);

  // from se incluye y to no se incluye
  bool inside(PeriodRange r, DateTime d) => !d.isBefore(r.from) && d.isBefore(r.to);

  test('la semana va de lunes 00:00 al lunes siguiente 00:00', () {
    final range = periodRange(MusclePeriod.week, wednesday);

    expect(range.from, DateTime(2026, 11, 30));
    expect(range.to, DateTime(2026, 12, 7));
  });

  test('el lunes y el domingo están en la misma semana que el resto de días', () {
    final monday = periodRange(MusclePeriod.week, DateTime(2026, 11, 30, 0, 10));
    final sunday = periodRange(MusclePeriod.week, DateTime(2026, 12, 6, 23, 50));

    expect(monday.from, DateTime(2026, 11, 30));
    expect(sunday.from, DateTime(2026, 11, 30));
  });

  test('un entrenamiento del domingo a las 23:50 cuenta en la semana que acaba y no en la siguiente', () {
    final sunday = DateTime(2026, 12, 6, 23, 50);
    final thisWeek = periodRange(MusclePeriod.week, wednesday);
    final nextWeek = periodRange(MusclePeriod.week, DateTime(2026, 12, 7, 10));

    expect(inside(thisWeek, sunday), true);
    expect(inside(nextWeek, sunday), false);
  });

  test('un entrenamiento del lunes a las 00:10 cuenta en la semana siguiente', () {
    final monday = DateTime(2026, 12, 7, 0, 10);
    final thisWeek = periodRange(MusclePeriod.week, wednesday);
    final nextWeek = periodRange(MusclePeriod.week, DateTime(2026, 12, 7, 10));

    expect(inside(thisWeek, monday), false);
    expect(inside(nextWeek, monday), true);
  });

  test('la semana cruza el cambio de mes y de año', () {
    final range = periodRange(MusclePeriod.week, DateTime(2027, 1, 1, 9));

    expect(range.from, DateTime(2026, 12, 28));
    expect(range.to, DateTime(2027, 1, 4));
  });

  test('el mes es el mes natural, también diciembre', () {
    final november = periodRange(MusclePeriod.month, DateTime(2026, 11, 15));
    final december = periodRange(MusclePeriod.month, wednesday);

    expect(november.from, DateTime(2026, 11, 1));
    expect(november.to, DateTime(2026, 12, 1));
    expect(december.from, DateTime(2026, 12, 1));
    expect(december.to, DateTime(2027, 1, 1));
  });

  test('el tono de la semana sube con 1, 4, 7 y 10 series', () {
    final levels = [0, 1, 3, 4, 6, 7, 9, 10, 30].map((s) => intensityLevel(s, MusclePeriod.week));

    expect(levels, [0, 1, 1, 2, 2, 3, 3, 4, 4]);
  });

  test('el tono del mes sube con 1, 9, 17 y 25 series', () {
    final levels = [0, 1, 8, 9, 16, 17, 24, 25].map((s) => intensityLevel(s, MusclePeriod.month));

    expect(levels, [0, 1, 1, 2, 2, 3, 3, 4]);
  });

  test('cada músculo de la figura hereda el tono de su grupo', () {
    final levels = muscleLevels({'LEGS': 3, 'CHEST': 1, 'CARDIO': 4});

    expect(levels['QUADS'], 3);
    expect(levels['GLUTES'], 3);
    expect(levels['UPPER_CHEST'], 1);
    expect(levels['LOWER_CHEST'], 1);
    // Sin entrenar, gris
    expect(levels['LATS'], 0);
    // El cardio no tiene músculo en la figura: solo salen los de la figura
    expect(levels.length, bodyMuscles.length);
  });

  test('cada músculo de la figura tiene un grupo que existe en el backend, y ninguno es cardio', () {
    for (final m in bodyMuscles.values) {
      expect(categoryNames.containsKey(m.category), true, reason: m.id);
      expect(m.category, isNot('CARDIO'), reason: m.id);
    }
  });

  test('PeriodMuscles.fromJson lee los grupos, sus ejercicios y la última fecha', () {
    final muscles = PeriodMuscles.fromJson({
      'from': '2026-11-29T23:00:00.000Z',
      'to': '2026-12-06T23:00:00.000Z',
      'totalSessions': 2,
      'groups': [
        {
          'category': 'LEGS',
          'sets': 7,
          'volume': 4200,
          'lastDate': '2026-12-01T17:30:00.000Z',
          'exercises': [
            {'_id': 'e1', 'name': 'Sentadilla', 'sets': 4},
            {'_id': 'e2', 'name': 'Prensa', 'sets': 3},
          ],
        },
      ],
    });

    expect(muscles.isEmpty, false);
    expect(muscles.setsOf('LEGS'), 7);
    expect(muscles.setsOf('CHEST'), 0);
    expect(muscles.group('LEGS')!.volume, 4200);
    expect(muscles.group('LEGS')!.exercises.map((e) => e.name), ['Sentadilla', 'Prensa']);
    expect(muscles.group('LEGS')!.lastDate, DateTime.utc(2026, 12, 1, 17, 30).toLocal());
  });

  test('un periodo sin entrenamientos está vacío', () {
    final muscles = PeriodMuscles.fromJson({'from': '2026-11-30T00:00:00.000Z', 'to': '2026-12-31T00:00:00.000Z', 'totalSessions': 0, 'groups': []});

    expect(muscles.isEmpty, true);
    expect(muscles.groups, isEmpty);
  });
}
