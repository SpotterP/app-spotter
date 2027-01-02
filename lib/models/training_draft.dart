import 'training.dart';
import 'workout.dart';

// Un entrenamiento a medias, guardado en el móvil para no perderlo si se cierra la app o se va la red.
// Guarda de quién es, qué rutina era (si tenía), cuándo empezó y los ejercicios con las series apuntadas.
class TrainingDraft {
  final String userId;
  // La rutina que se estaba haciendo. Son null si era un entrenamiento libre
  final String? workoutId;
  final String? workoutName;
  final DateTime startedAt;
  final List<ActiveExercise> exercises;

  TrainingDraft({required this.userId, required this.workoutId, required this.workoutName, required this.startedAt, required this.exercises});

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'workoutId': workoutId,
        'workoutName': workoutName,
        'startedAt': startedAt.toIso8601String(),
        'exercises': exercisesToJson(exercises),
      };

  // Lee un borrador guardado. Si falta algo importante o está roto devuelve null, y se ignora
  static TrainingDraft? fromJson(dynamic json) {
    if (json is! Map || json['userId'] is! String || json['startedAt'] is! String) return null;

    final startedAt = DateTime.tryParse(json['startedAt'] as String);
    if (startedAt == null) return null;

    final exercises = exercisesFromJson(json['exercises']);
    if (exercises == null) return null;

    return TrainingDraft(
      userId: json['userId'] as String,
      workoutId: json['workoutId'] as String?,
      workoutName: json['workoutName'] as String?,
      startedAt: startedAt,
      exercises: exercises,
    );
  }

  // Series de trabajo apuntadas en todo el borrador: el calentamiento no cuenta
  int get doneSets => exercises.fold(0, (sum, e) => sum + e.workingSets);
}

// Los ejercicios con sus series, para guardarlos en el móvil
List<Map<String, dynamic>> exercisesToJson(List<ActiveExercise> exercises) => [
      for (final e in exercises)
        {
          'exercise': {'_id': e.exercise.id, 'name': e.exercise.name, 'category': e.exercise.category},
          'plannedSets': e.plannedSets,
          'plannedReps': e.plannedReps,
          if (e.supersetGroup != null) 'supersetGroup': e.supersetGroup,
          if (e.height != null) 'height': e.height,
          'sets': [
            for (final s in e.sets)
              {'reps': s.reps, 'weight': s.weight, 'type': s.type, if (s.rpe != null) 'rpe': s.rpe, if (s.note != null) 'note': s.note},
          ],
        },
    ];

// Lo contrario. Si algún ejercicio está roto devuelve null
List<ActiveExercise>? exercisesFromJson(dynamic json) {
  final exercises = <ActiveExercise>[];
  for (final item in (json as List? ?? [])) {
    if (item is! Map || item['exercise'] is! Map) return null;

    final rawHeight = item['height'];
    final height = rawHeight is num && rawHeight >= 0 && rawHeight <= 500 ? rawHeight.toDouble() : null;
    final exercise = ActiveExercise(
      exercise: Exercise.fromJson(Map<String, dynamic>.from(item['exercise'] as Map)),
      plannedSets: item['plannedSets'] as int?,
      plannedReps: item['plannedReps'] as int?,
      supersetGroup: item['supersetGroup'] as int?,
      height: height,
    );
    for (final set in (item['sets'] as List? ?? [])) {
      if (set is Map && set['reps'] is num && set['weight'] is num) {
        // Un borrador antiguo no trae el tipo: serie normal
        final type = setTypes.containsKey(set['type']) ? set['type'] as String : 'NORMAL';
        // Un borrador antiguo tampoco trae el RPE: sin RPE
        final rpe = set['rpe'] is int && set['rpe'] >= 1 && set['rpe'] <= 10 ? set['rpe'] as int : null;
        exercise.sets.add(ActiveSet(
          reps: (set['reps'] as num).toInt(),
          weight: (set['weight'] as num).toDouble(),
          type: type,
          rpe: rpe,
          note: cleanSetNote(set['note'] is String ? set['note'] as String : null),
        ));
      }
    }
    exercises.add(exercise);
  }
  return exercises;
}
