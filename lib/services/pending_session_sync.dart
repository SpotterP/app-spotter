import '../providers/auth_provider.dart';
import 'http_client.dart';
import 'pending_session_store.dart';
import 'progress_service.dart';
import 'workout_service.dart';

// Lo que pasó al intentar subir los pendientes
class SyncResult {
  // Cuántos se subieron (o ya estaban en el servidor)
  final int uploaded;
  // true si no se pudo seguir porque no hay red o el servidor no responde bien: se reintentará más tarde
  final bool offline;

  SyncResult({required this.uploaded, required this.offline});
}

// Sube al servidor los entrenamientos que quedaron pendientes por no tener red.
// Antes de subir cada uno mira si ya está en el servidor (la petición pudo llegar aunque la respuesta se perdiera),
// para no repetirlo. Un entreno que el servidor rechaza (un 4xx) se marca con su error y no se reintenta solo.
class PendingSessionSync {
  static Future<SyncResult> syncAll(AuthProvider auth) async {
    final user = auth.user;
    if (user == null) return SyncResult(uploaded: 0, offline: false);

    final pending = (await PendingSessionStore.list(user.id)).where((p) => p.error == null).toList();
    if (pending.isEmpty) return SyncResult(uploaded: 0, offline: false);

    // Los entrenamientos más recientes del servidor, para no subir dos veces el mismo
    final onServer = <int>{};
    try {
      final page = await ProgressService.sessionsPage(auth);
      onServer.addAll(page.sessions.map((s) => s.startedAt.millisecondsSinceEpoch));
    } on ApiException {
      return SyncResult(uploaded: 0, offline: true);
    }

    var uploaded = 0;
    for (final session in pending) {
      if (onServer.contains(session.startedAt.millisecondsSinceEpoch)) {
        await PendingSessionStore.remove(session);
        uploaded++;
        continue;
      }

      try {
        await WorkoutService.saveSession(
          auth,
          workoutId: session.workoutId,
          startedAt: session.startedAt,
          finishedAt: session.finishedAt,
          exercises: session.exercises,
          note: session.note,
          rating: session.rating,
          soreness: session.soreness,
        );
        await PendingSessionStore.remove(session);
        uploaded++;
      } on ApiException catch (e) {
        // Sin red o con el servidor caído, se queda como está y se prueba más tarde
        if (e.status == 0 || e.status >= 500) return SyncResult(uploaded: uploaded, offline: true);
        // Cualquier otro error es que el servidor no lo acepta: se apunta y se sigue con el siguiente
        await PendingSessionStore.markError(session, e.message);
      }
    }
    return SyncResult(uploaded: uploaded, offline: false);
  }
}
