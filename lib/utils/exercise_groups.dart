import '../models/progress.dart';
import 'session_stats.dart';

// "Tus ejercicios" agrupados por músculo, y cómo va cada uno según los entrenamientos cargados

// Los grupos en el orden en que se enseñan. Lo que no tenga grupo conocido va a "Otros"
const groupNames = {
  'LEGS': 'Piernas',
  'BACK': 'Espalda',
  'CHEST': 'Pecho',
  'SHOULDERS': 'Hombros',
  'ARMS': 'Brazos',
  'CORE': 'Core',
  'CARDIO': 'Cardio',
  'OTHER': 'Otros',
};

// Una vez que se hizo un ejercicio: el día, las series que cuentan (sin calentamiento) y la rutina
class ExerciseTime {
  final TrainingSession session;
  final List<SessionSet> sets;

  ExerciseTime(this.session, this.sets);

  num get topWeight => sets.fold<num>(0, (top, s) => s.weight > top ? s.weight : top);
  int get topReps => sets.fold<int>(0, (top, s) => s.reps > top ? s.reps : top);
  num get volume => setsVolume(sets);
}

// Todas las veces de cada ejercicio, de la más antigua a la última
Map<String, List<ExerciseTime>> exerciseHistory(List<TrainingSession> sessions) {
  final ordered = [...sessions]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  final history = <String, List<ExerciseTime>>{};

  for (final session in ordered) {
    for (final exercise in session.exercises) {
      final working = exercise.sets.where((s) => s.type != 'WARMUP').toList();
      final sets = working.isEmpty ? exercise.sets : working;
      if (sets.isEmpty) continue;
      history.putIfAbsent(exercise.id, () => []).add(ExerciseTime(session, sets));
    }
  }
  return history;
}

// Cómo va un ejercicio: su marca (kg, o repeticiones si va sin peso) y lo que ha cambiado desde la primera vez
class ExerciseTrend {
  final List<double> values;
  final bool weighted;
  final DateTime first;

  ExerciseTrend({required this.values, required this.weighted, required this.first});

  String get unit => weighted ? 'kg' : 'reps';
  double get change => values.last - values.first;
  double get top => values.reduce((a, b) => a > b ? a : b);
}

ExerciseTrend? trendOf(List<ExerciseTime>? times) {
  if (times == null || times.isEmpty) return null;
  final weighted = times.any((t) => t.topWeight > 0);

  return ExerciseTrend(
    values: [for (final t in times) (weighted ? t.topWeight : t.topReps).toDouble()],
    weighted: weighted,
    first: times.first.session.startedAt,
  );
}

// Reparte los ejercicios por grupo, en el orden de groupNames y sin grupos vacíos
Map<String, List<ProgressExercise>> groupExercises(List<ProgressExercise> exercises, Map<String, String> categories) {
  final groups = <String, List<ProgressExercise>>{for (final key in groupNames.keys) key: []};

  for (final exercise in exercises) {
    final category = categories[exercise.id];
    groups[groups.containsKey(category) ? category! : 'OTHER']!.add(exercise);
  }
  return groups..removeWhere((_, list) => list.isEmpty);
}

// Sin mayúsculas ni tildes, para que buscar "bulgara" encuentre "búlgara"
String foldText(String text) {
  const accents = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n', 'à': 'a', 'è': 'e', 'ò': 'o', 'ç': 'c'};
  return text.toLowerCase().trim().split('').map((c) => accents[c] ?? c).join();
}
