import '../models/progress.dart';

// Lo levantado en una lista de series: repeticiones × peso de cada una, sumado.
// El calentamiento no cuenta
num setsVolume(List<SessionSet> sets) => sets
    .where((set) => set.type != 'WARMUP')
    .fold<num>(0, (sum, set) => sum + set.reps * set.weight);

// Lo levantado en todo el entrenamiento
num sessionVolume(TrainingSession session) => session.exercises
    .fold<num>(0, (sum, exercise) => sum + setsVolume(exercise.sets));

// La posición de la mejor serie: la de más peso y, si empatan, la de más repeticiones.
// Si hay varias iguales, la primera. El calentamiento no cuenta. Sin series, -1
int bestSetIndex(List<SessionSet> sets) {
  var best = -1;
  for (var i = 0; i < sets.length; i++) {
    if (sets[i].type == 'WARMUP') continue;
    if (best == -1 ||
        sets[i].weight > sets[best].weight ||
        (sets[i].weight == sets[best].weight &&
            sets[i].reps > sets[best].reps)) {
      best = i;
    }
  }
  return best;
}

// El entrenamiento anterior de la misma rutina: el más reciente que empezó antes que este.
// Un entrenamiento libre (sin rutina) no se compara con nada
TrainingSession? previousSession(
    TrainingSession session, List<TrainingSession> all) {
  if (session.workoutId == null) return null;
  TrainingSession? previous;
  for (final other in all) {
    final sameRoutine = other.id != session.id && other.workoutId == session.workoutId;
    if (sameRoutine && other.startedAt.isBefore(session.startedAt)) {
      if (previous == null || other.startedAt.isAfter(previous.startedAt)) {
        previous = other;
      }
    }
  }
  return previous;
}

// La duración en minutos. Es null si no se sabe cuándo terminó
int? sessionMinutes(TrainingSession session) {
  final end = session.finishedAt;
  if (end == null) return null;
  final minutes = end.difference(session.startedAt).inMinutes;
  return minutes < 0 ? 0 : minutes;
}

// La frase que compara con la última vez. Un entrenamiento libre no tiene frase (null)
String? comparisonText(TrainingSession session, List<TrainingSession> all) {
  if (session.workoutId == null) return null;
  final previous = previousSession(session, all);
  if (previous == null) return 'Es la primera vez que haces esta rutina';
  final difference = sessionVolume(session) - sessionVolume(previous);
  if (difference == 0) return 'Lo mismo que la última vez';
  return '${formatWeight(difference.abs())} kg ${difference > 0 ? 'más' : 'menos'} que la última vez';
}
