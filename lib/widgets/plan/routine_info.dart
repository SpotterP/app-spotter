import '../../models/period_muscles.dart';
import '../../models/workout.dart';
import '../today_card.dart';

// Las cifras y los músculos de una rutina, para Plan y su editor

String countLabel(int count, String one, String many) => '$count ${count == 1 ? one : many}';

int routineSets(Workout workout) => workout.exercises.fold(0, (sum, e) => sum + e.sets);

// "5 ejercicios, unos 50 min"
String routineSummary(Workout workout) => workout.exercises.isEmpty
    ? 'Sin ejercicios todavía'
    : '${countLabel(workout.exercises.length, 'ejercicio', 'ejercicios')}, unos ${estimatedMinutes(workout)} min';

// Músculos que trabaja, sin repetir y en orden: el músculo concreto si viene informado, y si no, su grupo
List<String> routineMuscles(Workout workout) {
  final seen = <String>{};
  final result = <String>[];
  for (final e in workout.exercises) {
    final raw = e.exercise.muscle?.trim();
    final category = e.exercise.category.trim().toUpperCase();
    final label = raw != null && raw.isNotEmpty ? raw : (category.isEmpty ? '' : categoryNames[category] ?? e.exercise.category);
    if (label.isNotEmpty && seen.add(label)) result.add(label);
  }
  return result;
}

// Los días de una rutina en texto: "Lunes y jueves"
String routineDays(Workout workout) {
  final names = [
    for (final (key, name) in weekDays)
      if (workout.days.contains(key)) name,
  ];
  if (names.isEmpty) return 'Sin día esta semana';
  if (names.length == 1) return names.first;
  final rest = names.sublist(1).map((n) => n.toLowerCase()).toList();
  final last = rest.removeLast();
  return '${[names.first, ...rest].join(', ')} y $last';
}

// Los músculos como una frase: "Cuádriceps, glúteos e isquios"
String musclePhrase(List<String> muscles) {
  if (muscles.length < 2) return muscles.join();
  final rest = [for (final m in muscles.skip(1)) m.toLowerCase()];
  final last = rest.removeLast();
  final and = last.startsWith('i') || last.startsWith('hi') ? 'e' : 'y';
  return '${[muscles.first, ...rest].join(', ')} $and $last';
}
