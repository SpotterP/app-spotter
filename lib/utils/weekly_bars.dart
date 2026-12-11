import '../models/progress.dart';

enum WeekMetric { duration, volume, repetitions }

enum WeekPeriod { threeMonths, year, all }

// Cuántas semanas enseña cada periodo (todo = todas las que hay)
int? _weeksOfPeriod(WeekPeriod period) => switch (period) {
      WeekPeriod.threeMonths => 13,
      WeekPeriod.year => 52,
      WeekPeriod.all => null,
    };

// Las últimas semanas del periodo elegido. Las semanas sin entrenar vienen con ceros y se quedan: no se saltan
List<WeekVolume> weeksOf(List<WeekVolume> weeks, WeekPeriod period) {
  final count = _weeksOfPeriod(period);
  if (count == null || count >= weeks.length) return weeks;
  return weeks.sublist(weeks.length - count);
}

// El valor de una semana según el dato elegido
double weekValue(WeekVolume week, WeekMetric metric) => switch (metric) {
      WeekMetric.duration => week.durationMinutes.toDouble(),
      WeekMetric.volume => week.volume.toDouble(),
      WeekMetric.repetitions => week.repetitions.toDouble(),
    };

// Los minutos escritos como horas: "3 h", "1 h 30 min" o "45 min"
String formatMinutes(num minutes) {
  final total = minutes.round();
  final hours = total ~/ 60;
  final rest = total % 60;
  if (hours == 0) return '$rest min';
  return rest == 0 ? '$hours h' : '$hours h $rest min';
}
