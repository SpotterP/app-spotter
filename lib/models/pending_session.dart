import 'soreness.dart';
import 'training.dart';
import 'training_draft.dart';

// Un entrenamiento terminado que todavía no está en el servidor (porque no había red al acabarlo).
// Se guarda en el móvil y se sube solo cuando se puede.
class PendingSession {
  final String userId;
  final String? workoutId;
  final String? workoutName;
  final DateTime startedAt;
  // Cuándo terminó de verdad, no cuándo se sube
  final DateTime finishedAt;
  final List<ActiveExercise> exercises;
  final String? note;
  final int? rating;
  final String? location;
  final List<Soreness> soreness;
  // Si el servidor lo ha rechazado, lo que dijo. Entonces no se vuelve a intentar solo
  String? error;

  PendingSession({
    required this.userId,
    required this.workoutId,
    required this.workoutName,
    required this.startedAt,
    required this.finishedAt,
    required this.exercises,
    this.note,
    this.rating,
    this.location,
    this.soreness = const [],
    this.error,
  });

  // Lo que identifica al entreno: el momento en que empezó, en milisegundos (como lo guarda el servidor)
  String get id => startedAt.toUtc().millisecondsSinceEpoch.toString();

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'workoutId': workoutId,
        'workoutName': workoutName,
        'startedAt': startedAt.toIso8601String(),
        'finishedAt': finishedAt.toIso8601String(),
        'exercises': exercisesToJson(exercises),
        'note': note,
        'rating': rating,
        'location': location,
        'soreness': [for (final s in soreness) s.toJson()],
        'error': error,
      };

  // Lee uno guardado. Si está roto devuelve null y se ignora
  static PendingSession? fromJson(dynamic json) {
    if (json is! Map || json['userId'] is! String || json['startedAt'] is! String || json['finishedAt'] is! String) return null;

    final startedAt = DateTime.tryParse(json['startedAt'] as String);
    final finishedAt = DateTime.tryParse(json['finishedAt'] as String);
    final exercises = exercisesFromJson(json['exercises']);
    if (startedAt == null || finishedAt == null || exercises == null) return null;

    return PendingSession(
      userId: json['userId'] as String,
      workoutId: json['workoutId'] as String?,
      workoutName: json['workoutName'] as String?,
      startedAt: startedAt,
      finishedAt: finishedAt,
      exercises: exercises,
      note: json['note'] as String?,
      rating: json['rating'] as int?,
      location: json['location'] as String?,
      soreness: Soreness.listFromJson(json['soreness']),
      error: json['error'] as String?,
    );
  }
}
