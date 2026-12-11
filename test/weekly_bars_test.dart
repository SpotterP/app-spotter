import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/utils/weekly_bars.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 60 semanas seguidas, una vacía en medio
  final weeks = [
    for (var i = 0; i < 60; i++)
      WeekVolume(
        weekStart: DateTime(2026, 1, 5).add(Duration(days: 7 * i)),
        volume: i == 30 ? 0 : 1000 + i,
        durationMinutes: i == 30 ? 0 : 60,
        repetitions: i == 30 ? 0 : 100,
      ),
  ];

  group('weeksOf', () {
    test('3 meses son las últimas 13 semanas', () {
      final result = weeksOf(weeks, WeekPeriod.threeMonths);
      expect(result.length, 13);
      expect(result.last, weeks.last);
    });

    test('un año son las últimas 52', () {
      expect(weeksOf(weeks, WeekPeriod.year).length, 52);
    });

    test('todo enseña todas', () {
      expect(weeksOf(weeks, WeekPeriod.all).length, 60);
    });

    test('con pocas semanas enseña las que hay', () {
      expect(weeksOf(weeks.sublist(0, 4), WeekPeriod.threeMonths).length, 4);
    });

    test('la semana sin entrenar no se salta', () {
      final result = weeksOf(weeks, WeekPeriod.year);
      expect(result.where((w) => w.durationMinutes == 0).length, 1);
    });
  });

  test('weekValue saca el dato elegido', () {
    final week = WeekVolume(weekStart: DateTime(2026, 12, 7), volume: 1200, durationMinutes: 150, repetitions: 100);
    expect(weekValue(week, WeekMetric.duration), 150);
    expect(weekValue(week, WeekMetric.volume), 1200);
    expect(weekValue(week, WeekMetric.repetitions), 100);
  });

  test('formatMinutes escribe horas y minutos', () {
    expect(formatMinutes(180), '3 h');
    expect(formatMinutes(90), '1 h 30 min');
    expect(formatMinutes(45), '45 min');
    expect(formatMinutes(0), '0 min');
  });
}
