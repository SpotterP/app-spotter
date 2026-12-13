import 'progress.dart';

// Un entrenamiento de una amiga: lo que ella deja ver. No trae nota, valoración, molestias ni calorías
class FriendSession {
  final TrainingSession session;
  // El nombre de su rutina. Es null si lo empezó de cero
  final String? workoutName;
  // Solo las fotos que ha compartido con sus amigas
  final List<String> photoIds;

  FriendSession({required this.session, this.workoutName, this.photoIds = const []});

  String get title => workoutName ?? 'Entrenamiento libre';

  factory FriendSession.fromJson(Map<String, dynamic> json) => FriendSession(
        session: TrainingSession.fromJson(json),
        workoutName: json['workoutName'] as String?,
        photoIds: [for (final photo in (json['photos'] as List? ?? [])) photo['_id'] as String],
      );
}

class FriendSessionsPage {
  final List<FriendSession> sessions;
  final bool hasNextPage;

  FriendSessionsPage({required this.sessions, required this.hasNextPage});

  factory FriendSessionsPage.fromJson(Map<String, dynamic> json) => FriendSessionsPage(
        sessions: [
          for (final session in (json['sessions'] as List? ?? []))
            FriendSession.fromJson(session as Map<String, dynamic>)
        ],
        hasNextPage: (json['pagination'] as Map?)?['hasNextPage'] as bool? ?? false,
      );
}
